//
//  CorrectionLayer.swift
//  Photoscope
//

import Foundation
import CoreGraphics

// MARK: - Mask type

enum MaskType: String, CaseIterable, Identifiable, Codable {
    case linearGradient = "Linear Gradient"
    case radialGradient = "Radial Gradient"
    case rectangle      = "Rectangle"
    case ellipse        = "Ellipse"
    case brush          = "Brush"
    case luminanceRange = "Luminance Range"
    case colorRange     = "Color Range"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .linearGradient: "rectangle.lefthalf.inset.filled"
        case .radialGradient: "circle.lefthalf.filled"
        case .rectangle:      "rectangle"
        case .ellipse:        "oval"
        case .brush:          "paintbrush"
        case .luminanceRange: "circle.dotted.circle"
        case .colorRange:     "eyedropper.halffull"
        }
    }
}

// MARK: - Brush mask strokes
// Stroke points are normalised 0-1, origin top-left of the image.

struct BrushMaskStroke: Identifiable, Equatable, Codable {
    private enum CodingKeys: String, CodingKey {
        case id, points, brushSize, opacity, hardness, isErasing
    }

    let id: UUID
    var points: [CGPoint]
    /// Diameter as a fraction of the longest image dimension.
    var brushSize: Double
    /// Per-stroke mask contribution, where 1 paints fully white.
    var opacity: Double
    /// Hard center fraction before the soft edge falloff begins.
    var hardness: Double
    /// Eraser strokes subtract from the accumulated brush mask.
    var isErasing: Bool

    init(
        id: UUID = UUID(),
        points: [CGPoint] = [],
        brushSize: Double = 0.05,
        opacity: Double = 1.0,
        hardness: Double = 0.75,
        isErasing: Bool = false
    ) {
        self.id = id
        self.points = points
        self.brushSize = brushSize
        self.opacity = opacity
        self.hardness = hardness
        self.isErasing = isErasing
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        points = try c.decodeIfPresent([CGPoint].self, forKey: .points) ?? []
        brushSize = try c.decodeIfPresent(Double.self, forKey: .brushSize) ?? 0.05
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        hardness = try c.decodeIfPresent(Double.self, forKey: .hardness) ?? 0.75
        isErasing = try c.decodeIfPresent(Bool.self, forKey: .isErasing) ?? false
    }
}

// MARK: - Mask parameters
// All points are normalised 0-1, origin top-left of the image.

struct MaskParameters: Equatable, Codable {
    private enum CodingKeys: String, CodingKey {
        case startPoint, endPoint, feather, invert
        case brushSize, brushOpacity, brushHardness
        case luminanceMin, luminanceMax
        case targetRed, targetGreen, targetBlue, colorTolerance
    }

    /// For gradients: gradient start.  For shapes: top-left corner.
    var startPoint: CGPoint = CGPoint(x: 0.5, y: 0.1)
    /// For gradients: gradient end.    For shapes: bottom-right corner.
    var endPoint:   CGPoint = CGPoint(x: 0.5, y: 0.9)
    /// Blur falloff as a fraction of the longest image dimension (0–0.5).
    var feather:    Double  = 0.08
    var invert:     Bool    = false

    /// Defaults used by future brush UI when creating new strokes.
    /// Existing strokes store their own copy so later parameter changes do not
    /// rewrite historical paint.
    var brushSize: Double = 0.05
    var brushOpacity: Double = 1.0
    var brushHardness: Double = 0.75

    /// Luminance-range masks include pixels in this normalised brightness interval.
    /// Defaults cover the full range so selecting the mask type is non-destructive
    /// until dedicated controls are added.
    var luminanceMin: Double = 0.0
    var luminanceMax: Double = 1.0

    /// Color-range masks include pixels near this normalised RGB target.
    /// The default tolerance is intentionally broad, matching the whole image
    /// until UI can expose eyedropper/range controls.
    var targetRed:   Double = 0.5
    var targetGreen: Double = 0.5
    var targetBlue:  Double = 0.5
    var colorTolerance: Double = 1.75

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startPoint = try c.decodeIfPresent(CGPoint.self, forKey: .startPoint) ?? CGPoint(x: 0.5, y: 0.1)
        endPoint = try c.decodeIfPresent(CGPoint.self, forKey: .endPoint) ?? CGPoint(x: 0.5, y: 0.9)
        feather = try c.decodeIfPresent(Double.self, forKey: .feather) ?? 0.08
        invert = try c.decodeIfPresent(Bool.self, forKey: .invert) ?? false
        brushSize = try c.decodeIfPresent(Double.self, forKey: .brushSize) ?? 0.05
        brushOpacity = try c.decodeIfPresent(Double.self, forKey: .brushOpacity) ?? 1.0
        brushHardness = try c.decodeIfPresent(Double.self, forKey: .brushHardness) ?? 0.75
        luminanceMin = try c.decodeIfPresent(Double.self, forKey: .luminanceMin) ?? 0.0
        luminanceMax = try c.decodeIfPresent(Double.self, forKey: .luminanceMax) ?? 1.0
        targetRed = try c.decodeIfPresent(Double.self, forKey: .targetRed) ?? 0.5
        targetGreen = try c.decodeIfPresent(Double.self, forKey: .targetGreen) ?? 0.5
        targetBlue = try c.decodeIfPresent(Double.self, forKey: .targetBlue) ?? 0.5
        colorTolerance = try c.decodeIfPresent(Double.self, forKey: .colorTolerance) ?? 1.75
    }
}

struct LayerMask: Equatable, Codable {
    private enum CodingKeys: String, CodingKey {
        case type, params, brushStrokes
    }

    var type:   MaskType       = .linearGradient
    var params: MaskParameters = MaskParameters()
    var brushStrokes: [BrushMaskStroke] = []

    init() {}

    init(
        type: MaskType = .linearGradient,
        params: MaskParameters = MaskParameters(),
        brushStrokes: [BrushMaskStroke] = []
    ) {
        self.type = type
        self.params = params
        self.brushStrokes = brushStrokes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(MaskType.self, forKey: .type) ?? .linearGradient
        params = try c.decodeIfPresent(MaskParameters.self, forKey: .params) ?? MaskParameters()
        brushStrokes = try c.decodeIfPresent([BrushMaskStroke].self, forKey: .brushStrokes) ?? []
    }
}

// MARK: - Blend mode

nonisolated enum LayerBlendMode: String, CaseIterable, Identifiable, Codable {
    case normal    = "Normal"
    case multiply  = "Multiply"
    case screen    = "Screen"
    case overlay   = "Overlay"
    case softLight = "Soft Light"
    case hardLight = "Hard Light"

    var id: String { rawValue }

    var ciFilterName: String {
        switch self {
        case .normal:    return ""                      // handled via CIBlendWithMask
        case .multiply:  return "CIMultiplyBlendMode"
        case .screen:    return "CIScreenBlendMode"
        case .overlay:   return "CIOverlayBlendMode"
        case .softLight: return "CISoftLightBlendMode"
        case .hardLight: return "CIHardLightBlendMode"
        }
    }
}

// MARK: - Correction layer

struct CorrectionLayer: Identifiable, Equatable, Codable {
    /// Explicit Codable so the persisted UUID is restored rather than regenerated.
    private enum CodingKeys: String, CodingKey {
        case id, name, isVisible, opacity, blendMode, adjustments, mask
    }

    let id:          UUID             // not given a default here; init/decode both supply it
    var name:        String
    var isVisible:   Bool             = true
    var opacity:     Double           = 1.0
    var blendMode:   LayerBlendMode   = .normal
    var adjustments: ColorAdjustments = ColorAdjustments()
    var mask:        LayerMask        = LayerMask()

    /// Memberwise init — generates a fresh UUID (normal in-app creation).
    init(name: String) {
        self.id   = UUID()
        self.name = name
    }

    static func == (lhs: CorrectionLayer, rhs: CorrectionLayer) -> Bool { lhs.id == rhs.id }
}
