//
//  LayerCompositor.swift
//  Photoscope
//
//  Composites correction layers onto the base-processed image.
//  Each layer's adjustments are applied to the original source image;
//  CIBlendWithMask (Metal-backed) blends the result into the composite
//  according to the layer mask.

import CoreImage
import CoreGraphics

enum LayerCompositor {

    /// Composite all visible correction layers on top of `base` and return a rendered CGImage.
    static func composite(
        source:  CGImage,
        base:    CIImage,
        layers:  [CorrectionLayer]
    ) -> CGImage? {
        var result = base

        for layer in layers where layer.isVisible {
            // Apply this layer's own adjustments to the ORIGINAL source
            let layerCI = ImageProcessor.applyToCIImage(layer.adjustments, source: source)

            // Render the mask as a greyscale CIImage (white = show layer, black = show base)
            var maskCI = renderMask(layer.mask, extent: base.extent)

            // Scale mask luminance by opacity
            if layer.opacity < 0.999,
               let f = CIFilter(name: "CIColorMatrix", parameters: [
                   kCIInputImageKey: maskCI,
                   "inputRVector": CIVector(x: CGFloat(layer.opacity), y: 0, z: 0, w: 0),
                   "inputGVector": CIVector(x: 0, y: CGFloat(layer.opacity), z: 0, w: 0),
                   "inputBVector": CIVector(x: 0, y: 0, z: CGFloat(layer.opacity), w: 0),
                   "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)
               ]), let o = f.outputImage {
                maskCI = o
            }

            // For non-normal blend modes, pre-blend layerCI onto result first
            let foreground: CIImage
            if layer.blendMode != .normal,
               let f = CIFilter(name: layer.blendMode.ciFilterName, parameters: [
                   kCIInputImageKey:           layerCI,
                   kCIInputBackgroundImageKey: result
               ]), let o = f.outputImage {
                foreground = o
            } else {
                foreground = layerCI
            }

            // CIBlendWithMask: white mask → foreground, black mask → result (background)
            if let f = CIFilter(name: "CIBlendWithMask", parameters: [
                kCIInputImageKey:           foreground,
                kCIInputBackgroundImageKey: result,
                "inputMaskImage":           maskCI
            ]), let o = f.outputImage {
                result = o.cropped(to: base.extent)
            }
        }

        return ImageProcessor.ciContext.createCGImage(result, from: result.extent)
    }

    // MARK: - Mask rendering

    static func renderMask(_ mask: LayerMask, extent: CGRect) -> CIImage {
        let raw = buildMask(mask, extent: extent)
        if mask.params.invert {
            return CIFilter(name: "CIColorInvert",
                            parameters: [kCIInputImageKey: raw])?.outputImage?
                           .cropped(to: extent) ?? raw
        }
        return raw
    }

    private static func buildMask(_ mask: LayerMask, extent: CGRect) -> CIImage {
        let p = mask.params
        let w = extent.width, h = extent.height

        // Normalised → CI pixels (CI origin = bottom-left, so flip Y)
        func ciPt(_ normalised: CGPoint) -> CGPoint {
            CGPoint(x: normalised.x * w + extent.minX,
                    y: (1 - normalised.y) * h + extent.minY)
        }

        let s = ciPt(p.startPoint)
        let e = ciPt(p.endPoint)
        let featherPx = CGFloat(p.feather) * max(w, h)

        switch mask.type {

        case .linearGradient:
            if let f = CIFilter(name: "CILinearGradient") {
                f.setValue(CIVector(x: s.x, y: s.y), forKey: "inputPoint0")
                f.setValue(CIVector(x: e.x, y: e.y), forKey: "inputPoint1")
                f.setValue(CIColor.white,             forKey: "inputColor0")
                f.setValue(CIColor.black,             forKey: "inputColor1")
                if let o = f.outputImage { return o.cropped(to: extent) }
            }

        case .radialGradient:
            let radius = hypot(e.x - s.x, e.y - s.y)
            if let f = CIFilter(name: "CIRadialGradient") {
                f.setValue(CIVector(x: s.x, y: s.y),       forKey: "inputCenter")
                f.setValue(max(0, radius - featherPx),      forKey: "inputRadius0")
                f.setValue(max(featherPx, radius),          forKey: "inputRadius1")
                f.setValue(CIColor.white,                   forKey: "inputColor0")
                f.setValue(CIColor.black,                   forKey: "inputColor1")
                if let o = f.outputImage { return o.cropped(to: extent) }
            }

        case .rectangle, .ellipse:
            return shapesMask(mask, extent: extent, s: s, e: e, feather: featherPx)
        }

        return CIImage(color: .white).cropped(to: extent)
    }

    /// Rasterises a rectangle or ellipse into a greyscale CGContext then wraps as CIImage.
    private static func shapesMask(_ mask: LayerMask, extent: CGRect,
                                   s: CGPoint, e: CGPoint, feather: CGFloat) -> CIImage {
        let iw = max(1, Int(extent.width))
        let ih = max(1, Int(extent.height))
        var px = [UInt8](repeating: 0, count: iw * ih)
        let cs = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(data: &px, width: iw, height: ih,
                                  bitsPerComponent: 8, bytesPerRow: iw,
                                  space: cs, bitmapInfo: 0) else {
            return CIImage(color: .white).cropped(to: extent)
        }

        let rect = CGRect(x: min(s.x, e.x) - extent.minX,
                          y: min(s.y, e.y) - extent.minY,
                          width: abs(e.x - s.x), height: abs(e.y - s.y))

        ctx.setFillColor(gray: 1, alpha: 1)
        if mask.type == .ellipse { ctx.fillEllipse(in: rect) }
        else                      { ctx.fill(rect) }

        guard let cgMask = ctx.makeImage() else {
            return CIImage(color: .white).cropped(to: extent)
        }

        var ci = CIImage(cgImage: cgMask)
            .transformed(by: CGAffineTransform(translationX: extent.minX, y: extent.minY))

        if feather > 0.5 {
            ci = ci.applyingGaussianBlur(sigma: Double(feather)).cropped(to: extent)
        }
        return ci
    }
}
