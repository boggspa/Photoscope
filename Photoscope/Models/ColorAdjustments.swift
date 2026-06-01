//
//  ColorAdjustments.swift
//  Photoscope
//

import Foundation

nonisolated struct ColorAdjustments: Equatable, Codable {
    var transform:      TransformSettings = TransformSettings()
    var brightness:     Double = 0.0     // -1.0 … 1.0
    var iso:            Int    = 0       //  0 = native; otherwise target ISO (exposure gain)
    var contrast:       Double = 1.0     //  0.5  … 2.0
    var whiteBalance:   Double = 6500    // Kelvin  2000 … 12000
    var tint:           Double = 0.0     // -150 … +150  (green ← 0 → magenta)
    var highlights:     Double = 0.0     // -1.0 … 1.0
    var mids:           Double = 0.0     // -1.0 … 1.0
    var shadows:        Double = 0.0     // -1.0 … 1.0
    var vibrance:       Double = 0.0     // -1.0 … 1.0
    var saturation:     Double = 1.0     //  0.0 … 2.0
    var vignette:       Double = 0.0     //  0.0 … 2.0
    var noiseReduction: Double = 0.0     //  0.0 … 1.0 luminance/detail noise reduction
    var chromaNoiseReduction: Double = 0.0 // 0.0 … 1.0 chroma/color noise reduction

    // RAW Recovery (for intelligent highlight/shadow recovery)
    var highlightRecovery: Double = 0.0  //  0.0 … 1.0  (strength for RAW highlight recovery)
    var shadowLift:        Double = 0.0  //  0.0 … 1.0  (strength for RAW shadow lift)

    // Lens Corrections (distortion, CA, vignetting)
    var applyLensCorrections: Bool = true    // Enable/disable all lens corrections
    var lensCorrectionProfile: LensProfile? = nil  // Active lens correction profile
    var lensCorrectionStrength: Double = 1.0  //  0.0 … 1.0  (multiplier for all corrections)

    // Camera Profile (color matrix)
    var applyCameraProfile: Bool = true      // Enable/disable camera color profile
    var cameraProfile: CameraProfile? = nil  // Active camera profile
    var cameraProfileStrength: Double = 1.0  //  0.0 … 1.0  (blend camera profile toward neutral)

    var hueVsHue:       HueVsHue        = HueVsHue()
    var curves:         CurveAdjustments = CurveAdjustments()
    var splitTone:      SplitToneSettings = SplitToneSettings()
    var fx:             FXSettings      = FXSettings()
}

fileprivate extension ColorAdjustments {
    enum CodingKeys: String, CodingKey {
        case transform
        case brightness
        case iso
        case contrast
        case whiteBalance
        case tint
        case highlights
        case mids
        case shadows
        case vibrance
        case saturation
        case vignette
        case noiseReduction
        case chromaNoiseReduction
        case highlightRecovery
        case shadowLift
        case applyLensCorrections
        case lensCorrectionProfile
        case lensCorrectionStrength
        case applyCameraProfile
        case cameraProfile
        case cameraProfileStrength
        case hueVsHue
        case curves
        case splitTone
        case fx
    }
}

extension ColorAdjustments {
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        transform = try container.decodeIfPresent(TransformSettings.self, forKey: .transform) ?? TransformSettings()
        brightness = try container.decodeIfPresent(Double.self, forKey: .brightness) ?? 0
        iso = try container.decodeIfPresent(Int.self, forKey: .iso) ?? 0
        contrast = try container.decodeIfPresent(Double.self, forKey: .contrast) ?? 1
        whiteBalance = try container.decodeIfPresent(Double.self, forKey: .whiteBalance) ?? 6500
        tint = try container.decodeIfPresent(Double.self, forKey: .tint) ?? 0
        highlights = try container.decodeIfPresent(Double.self, forKey: .highlights) ?? 0
        mids = try container.decodeIfPresent(Double.self, forKey: .mids) ?? 0
        shadows = try container.decodeIfPresent(Double.self, forKey: .shadows) ?? 0
        vibrance = try container.decodeIfPresent(Double.self, forKey: .vibrance) ?? 0
        saturation = try container.decodeIfPresent(Double.self, forKey: .saturation) ?? 1
        vignette = try container.decodeIfPresent(Double.self, forKey: .vignette) ?? 0
        noiseReduction = try container.decodeIfPresent(Double.self, forKey: .noiseReduction) ?? 0
        chromaNoiseReduction = try container.decodeIfPresent(Double.self, forKey: .chromaNoiseReduction) ?? 0
        highlightRecovery = try container.decodeIfPresent(Double.self, forKey: .highlightRecovery) ?? 0
        shadowLift = try container.decodeIfPresent(Double.self, forKey: .shadowLift) ?? 0
        applyLensCorrections = try container.decodeIfPresent(Bool.self, forKey: .applyLensCorrections) ?? true
        lensCorrectionProfile = try container.decodeIfPresent(LensProfile.self, forKey: .lensCorrectionProfile)
        lensCorrectionStrength = try container.decodeIfPresent(Double.self, forKey: .lensCorrectionStrength) ?? 1
        applyCameraProfile = try container.decodeIfPresent(Bool.self, forKey: .applyCameraProfile) ?? true
        cameraProfile = try container.decodeIfPresent(CameraProfile.self, forKey: .cameraProfile)
        cameraProfileStrength = try container.decodeIfPresent(Double.self, forKey: .cameraProfileStrength) ?? 1
        hueVsHue = try container.decodeIfPresent(HueVsHue.self, forKey: .hueVsHue) ?? HueVsHue()
        curves = try container.decodeIfPresent(CurveAdjustments.self, forKey: .curves) ?? CurveAdjustments()
        splitTone = try container.decodeIfPresent(SplitToneSettings.self, forKey: .splitTone) ?? SplitToneSettings()
        fx = try container.decodeIfPresent(FXSettings.self, forKey: .fx) ?? FXSettings()
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(transform, forKey: .transform)
        try container.encode(brightness, forKey: .brightness)
        try container.encode(iso, forKey: .iso)
        try container.encode(contrast, forKey: .contrast)
        try container.encode(whiteBalance, forKey: .whiteBalance)
        try container.encode(tint, forKey: .tint)
        try container.encode(highlights, forKey: .highlights)
        try container.encode(mids, forKey: .mids)
        try container.encode(shadows, forKey: .shadows)
        try container.encode(vibrance, forKey: .vibrance)
        try container.encode(saturation, forKey: .saturation)
        try container.encode(vignette, forKey: .vignette)
        try container.encode(noiseReduction, forKey: .noiseReduction)
        try container.encode(chromaNoiseReduction, forKey: .chromaNoiseReduction)
        try container.encode(highlightRecovery, forKey: .highlightRecovery)
        try container.encode(shadowLift, forKey: .shadowLift)
        try container.encode(applyLensCorrections, forKey: .applyLensCorrections)
        try container.encodeIfPresent(lensCorrectionProfile, forKey: .lensCorrectionProfile)
        try container.encode(lensCorrectionStrength, forKey: .lensCorrectionStrength)
        try container.encode(applyCameraProfile, forKey: .applyCameraProfile)
        try container.encodeIfPresent(cameraProfile, forKey: .cameraProfile)
        try container.encode(cameraProfileStrength, forKey: .cameraProfileStrength)
        try container.encode(hueVsHue, forKey: .hueVsHue)
        try container.encode(curves, forKey: .curves)
        try container.encode(splitTone, forKey: .splitTone)
        try container.encode(fx, forKey: .fx)
    }
}

// MARK: - Transform

nonisolated struct TransformSettings: Equatable, Codable {
    /// Coarse rotation in 90° steps (e.g. –1 = 90° CCW, +1 = 90° CW).
    var rotationSteps: Int    = 0
    /// Fine-tune angle in degrees, −45 … +45.
    var fineAngle:     Double = 0
    var flipH:         Bool   = false
    var flipV:         Bool   = false
    /// Crop from each edge as a percentage of that dimension, 0 … 49.
    var cropTop:       Double = 0
    var cropBottom:    Double = 0
    var cropLeft:      Double = 0
    var cropRight:     Double = 0

    var totalRotation: Double { Double(rotationSteps) * 90 + fineAngle }

    var isIdentity: Bool {
        rotationSteps == 0 && fineAngle == 0 && !flipH && !flipV &&
        cropTop == 0 && cropBottom == 0 && cropLeft == 0 && cropRight == 0
    }
}

// MARK: - Hue vs Hue

/// Adjustments for a single hue band.
nonisolated struct HueBand: Equatable, Codable {
    var hue: Double = 0   // rotation  -30 … +30 °
    var sat: Double = 0   // saturation -1 … +1
}

nonisolated struct HueVsHue: Equatable, Codable {
    var red:     HueBand = .init()
    var yellow:  HueBand = .init()
    var green:   HueBand = .init()
    var cyan:    HueBand = .init()
    var blue:    HueBand = .init()
    var magenta: HueBand = .init()

    var isIdentity: Bool {
        [red, yellow, green, cyan, blue, magenta]
            .allSatisfy { $0.hue == 0 && $0.sat == 0 }
    }
}

// MARK: - Split Tone

nonisolated struct SplitToneBandSettings: Equatable, Codable {
    var hue: Double
    var saturation: Double
    var luma: Double

    init(hue: Double = 0, saturation: Double = 0, luma: Double = 0) {
        self.hue = hue
        self.saturation = saturation
        self.luma = luma
    }

    var isIdentity: Bool {
        saturation == 0 && luma == 0
    }
}

nonisolated struct SplitToneSettings: Equatable, Codable {
    var shadows: SplitToneBandSettings
    var highlights: SplitToneBandSettings

    init(
        shadows: SplitToneBandSettings = SplitToneBandSettings(hue: 220),
        highlights: SplitToneBandSettings = SplitToneBandSettings(hue: 45)
    ) {
        self.shadows = shadows
        self.highlights = highlights
    }

    var isIdentity: Bool {
        shadows.isIdentity && highlights.isIdentity
    }
}

// MARK: - Curves

/// A single control point on a tone curve (both axes normalised 0–1).
nonisolated struct CurvePoint: Equatable, Codable {
    var x: Double
    var y: Double
}

/// One channel's tone curve: an ordered list of control points + enabled flag.
nonisolated struct CurveChannel: Equatable, Codable {
    var points:  [CurvePoint] = [CurvePoint(x: 0, y: 0), CurvePoint(x: 1, y: 1)]
    var enabled: Bool         = true

    var isIdentity: Bool {
        !enabled || points.allSatisfy { abs($0.x - $0.y) < 0.005 }
    }

    mutating func reset() {
        points = [CurvePoint(x: 0, y: 0), CurvePoint(x: 1, y: 1)]
    }
}

nonisolated struct CurveAdjustments: Equatable, Codable {
    var master       = CurveChannel()
    var red          = CurveChannel()
    var green        = CurveChannel()
    var blue         = CurveChannel()
    var preserveLuma = false

    var isIdentity: Bool {
        !preserveLuma &&
        master.isIdentity && red.isIdentity &&
        green.isIdentity  && blue.isIdentity
    }
}

// MARK: - FX

nonisolated struct FXSettings: Equatable, Codable {
    var blurRadius:          Double = 0      //  0 … 20 px
    var sharpenAmount:       Double = 0      //  0 … 2
    var bloomIntensity:      Double = 0      //  0 … 1
    var bloomRadius:         Double = 10     //  2 … 30 px
    var grainAmount:         Double = 0      //  0 … 1
    var grainSize:           Double = 1.0    //  0.5 … 3
    var grainChroma:         Double = 0      //  0 … 1 color noise blend
    var chromaticAberration: Double = 0      //  0 … 15 px

    // Film Emulation Controls
    var filmFade:            Double = 0      // -1 … 1 (lifts blacks for dreamy look)
    var filmContrast:        Double = 0      // -1 … 1 (crushed blacks vs lifted shadows)
    var filmWarmth:          Double = 0      // -1 … 1 (cool to warm color shift)
    var filmSaturation:      Double = 0      // -1 … 1 (desaturate to oversaturate)
    var filmTint:            Double = 0      // -1 … 1 (green to magenta)
    var filmHalation:        Double = 0      //  0 … 1 (highlight glow intensity)
    var filmHalationRadius:  Double = 10     //  0 … 20 px (highlight glow spread)
    var filmHalationWarmth:  Double = 0.65   // -1 … 1 (cyan/red glow bias)
    var profileIntensity:    Double = 1.0    //  0 … 1 (strength of color profile)
    var splitToneShadows:    Double = 0      // -1 … 1 (cool to warm shadow shift)
    var splitToneHighlights: Double = 0      // -1 … 1 (cool to warm highlight shift)
    var filmColorProfile:    FilmColorProfile = .neutral
    var filmTonePreset:      TonePreset = .neutral

    init(
        blurRadius: Double = 0,
        sharpenAmount: Double = 0,
        bloomIntensity: Double = 0,
        bloomRadius: Double = 10,
        grainAmount: Double = 0,
        grainSize: Double = 1.0,
        grainChroma: Double = 0,
        chromaticAberration: Double = 0,
        filmFade: Double = 0,
        filmContrast: Double = 0,
        filmWarmth: Double = 0,
        filmSaturation: Double = 0,
        filmTint: Double = 0,
        filmHalation: Double = 0,
        filmHalationRadius: Double = 10,
        filmHalationWarmth: Double = 0.65,
        profileIntensity: Double = 1.0,
        splitToneShadows: Double = 0,
        splitToneHighlights: Double = 0,
        filmColorProfile: FilmColorProfile = .neutral,
        filmTonePreset: TonePreset = .neutral
    ) {
        self.blurRadius = blurRadius
        self.sharpenAmount = sharpenAmount
        self.bloomIntensity = bloomIntensity
        self.bloomRadius = bloomRadius
        self.grainAmount = grainAmount
        self.grainSize = grainSize
        self.grainChroma = grainChroma
        self.chromaticAberration = chromaticAberration
        self.filmFade = filmFade
        self.filmContrast = filmContrast
        self.filmWarmth = filmWarmth
        self.filmSaturation = filmSaturation
        self.filmTint = filmTint
        self.filmHalation = filmHalation
        self.filmHalationRadius = filmHalationRadius
        self.filmHalationWarmth = filmHalationWarmth
        self.profileIntensity = profileIntensity
        self.splitToneShadows = splitToneShadows
        self.splitToneHighlights = splitToneHighlights
        self.filmColorProfile = filmColorProfile
        self.filmTonePreset = filmTonePreset
    }

    var isIdentity: Bool {
        blurRadius == 0 && sharpenAmount == 0 &&
        bloomIntensity == 0 && grainAmount == 0 &&
        chromaticAberration == 0 && filmFade == 0 &&
        filmContrast == 0 && filmWarmth == 0 && filmSaturation == 0 &&
        filmTint == 0 && filmHalation == 0 && profileIntensity == 1.0 &&
        splitToneShadows == 0 && splitToneHighlights == 0 &&
        filmColorProfile == .neutral && filmTonePreset == .neutral
    }

    private enum CodingKeys: String, CodingKey {
        case blurRadius
        case sharpenAmount
        case bloomIntensity
        case bloomRadius
        case grainAmount
        case grainSize
        case grainChroma
        case chromaticAberration
        case filmFade
        case filmContrast
        case filmWarmth
        case filmSaturation
        case filmTint
        case filmHalation
        case filmHalationRadius
        case filmHalationWarmth
        case profileIntensity
        case splitToneShadows
        case splitToneHighlights
        case filmColorProfile
        case filmTonePreset
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            blurRadius: try container.decodeIfPresent(Double.self, forKey: .blurRadius) ?? 0,
            sharpenAmount: try container.decodeIfPresent(Double.self, forKey: .sharpenAmount) ?? 0,
            bloomIntensity: try container.decodeIfPresent(Double.self, forKey: .bloomIntensity) ?? 0,
            bloomRadius: try container.decodeIfPresent(Double.self, forKey: .bloomRadius) ?? 10,
            grainAmount: try container.decodeIfPresent(Double.self, forKey: .grainAmount) ?? 0,
            grainSize: try container.decodeIfPresent(Double.self, forKey: .grainSize) ?? 1.0,
            grainChroma: try container.decodeIfPresent(Double.self, forKey: .grainChroma) ?? 0,
            chromaticAberration: try container.decodeIfPresent(Double.self, forKey: .chromaticAberration) ?? 0,
            filmFade: try container.decodeIfPresent(Double.self, forKey: .filmFade) ?? 0,
            filmContrast: try container.decodeIfPresent(Double.self, forKey: .filmContrast) ?? 0,
            filmWarmth: try container.decodeIfPresent(Double.self, forKey: .filmWarmth) ?? 0,
            filmSaturation: try container.decodeIfPresent(Double.self, forKey: .filmSaturation) ?? 0,
            filmTint: try container.decodeIfPresent(Double.self, forKey: .filmTint) ?? 0,
            filmHalation: try container.decodeIfPresent(Double.self, forKey: .filmHalation) ?? 0,
            filmHalationRadius: try container.decodeIfPresent(Double.self, forKey: .filmHalationRadius) ?? 10,
            filmHalationWarmth: try container.decodeIfPresent(Double.self, forKey: .filmHalationWarmth) ?? 0.65,
            profileIntensity: try container.decodeIfPresent(Double.self, forKey: .profileIntensity) ?? 1.0,
            splitToneShadows: try container.decodeIfPresent(Double.self, forKey: .splitToneShadows) ?? 0,
            splitToneHighlights: try container.decodeIfPresent(Double.self, forKey: .splitToneHighlights) ?? 0,
            filmColorProfile: try container.decodeIfPresent(FilmColorProfile.self, forKey: .filmColorProfile) ?? .neutral,
            filmTonePreset: try container.decodeIfPresent(TonePreset.self, forKey: .filmTonePreset) ?? .neutral
        )
    }
}
