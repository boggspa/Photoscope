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

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .linearGradient: "rectangle.lefthalf.inset.filled"
        case .radialGradient: "circle.lefthalf.filled"
        case .rectangle:      "rectangle"
        case .ellipse:        "oval"
        }
    }
}

// MARK: - Mask parameters
// All points are normalised 0–1, origin top-left of the image.

struct MaskParameters: Equatable, Codable {
    /// For gradients: gradient start.  For shapes: top-left corner.
    var startPoint: CGPoint = CGPoint(x: 0.5, y: 0.1)
    /// For gradients: gradient end.    For shapes: bottom-right corner.
    var endPoint:   CGPoint = CGPoint(x: 0.5, y: 0.9)
    /// Blur falloff as a fraction of the longest image dimension (0–0.5).
    var feather:    Double  = 0.08
    var invert:     Bool    = false
}

struct LayerMask: Equatable, Codable {
    var type:   MaskType       = .linearGradient
    var params: MaskParameters = MaskParameters()
}

// MARK: - Blend mode

enum LayerBlendMode: String, CaseIterable, Identifiable, Codable {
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
