//
//  ColorAdjustments.swift
//  Photoscope
//

import Foundation

struct ColorAdjustments: Equatable, Codable {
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
    var noiseReduction: Double = 0.0     //  0.0 … 1.0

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
    var fx:             FXSettings      = FXSettings()
}

// MARK: - Transform

struct TransformSettings: Equatable, Codable {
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
struct HueBand: Equatable, Codable {
    var hue: Double = 0   // rotation  -30 … +30 °
    var sat: Double = 0   // saturation -1 … +1
}

struct HueVsHue: Equatable, Codable {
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

// MARK: - Curves

/// A single control point on a tone curve (both axes normalised 0–1).
struct CurvePoint: Equatable, Codable {
    var x: Double
    var y: Double
}

/// One channel's tone curve: an ordered list of control points + enabled flag.
struct CurveChannel: Equatable, Codable {
    var points:  [CurvePoint] = [CurvePoint(x: 0, y: 0), CurvePoint(x: 1, y: 1)]
    var enabled: Bool         = true

    var isIdentity: Bool {
        !enabled || points.allSatisfy { abs($0.x - $0.y) < 0.005 }
    }

    mutating func reset() {
        points = [CurvePoint(x: 0, y: 0), CurvePoint(x: 1, y: 1)]
    }
}

struct CurveAdjustments: Equatable, Codable {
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

struct FXSettings: Equatable, Codable {
    var blurRadius:          Double = 0      //  0 … 20 px
    var sharpenAmount:       Double = 0      //  0 … 2
    var bloomIntensity:      Double = 0      //  0 … 1
    var bloomRadius:         Double = 10     //  2 … 30 px
    var grainAmount:         Double = 0      //  0 … 1
    var grainSize:           Double = 1.0    //  0.5 … 3
    var chromaticAberration: Double = 0      //  0 … 15 px

    // Film Emulation Controls
    var filmFade:            Double = 0      // -1 … 1 (lifts blacks for dreamy look)
    var filmContrast:        Double = 0      // -1 … 1 (crushed blacks vs lifted shadows)
    var filmWarmth:          Double = 0      // -1 … 1 (cool to warm color shift)
    var filmSaturation:      Double = 0      // -1 … 1 (desaturate to oversaturate)

    var isIdentity: Bool {
        blurRadius == 0 && sharpenAmount == 0 &&
        bloomIntensity == 0 && grainAmount == 0 &&
        chromaticAberration == 0 && filmFade == 0 &&
        filmContrast == 0 && filmWarmth == 0 && filmSaturation == 0
    }
}
