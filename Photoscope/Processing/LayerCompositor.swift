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
    nonisolated static func composite(
        source:  CIImage,
        base:    CIImage,
        layers:  [CorrectionLayer]
    ) -> CGImage? {
        var result = base

        for layer in layers where layer.isVisible {
            // Apply this layer's own adjustments to the ORIGINAL source
            let layerCI = ImageProcessor.applyToCIImage(layer.adjustments, source: source)

            // Render the mask as a greyscale CIImage (white = show layer, black = show base)
            var maskCI = renderMask(layer.mask, source: source, extent: base.extent)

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

    nonisolated static func renderMask(_ mask: LayerMask, source: CIImage, extent: CGRect) -> CIImage {
        let raw = buildMask(mask, source: source, extent: extent)
        if mask.params.invert {
            return CIFilter(name: "CIColorInvert",
                            parameters: [kCIInputImageKey: raw])?.outputImage?
                           .cropped(to: extent) ?? raw
        }
        return raw
    }

    nonisolated static func renderMask(_ mask: LayerMask, extent: CGRect) -> CIImage {
        let fallbackSource = CIImage(color: .white).cropped(to: extent)
        return renderMask(mask, source: fallbackSource, extent: extent)
    }

    nonisolated private static func buildMask(_ mask: LayerMask, source: CIImage, extent: CGRect) -> CIImage {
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

        case .brush:
            return brushMask(mask.brushStrokes, extent: extent)

        case .luminanceRange:
            return luminanceRangeMask(source: source, extent: extent, params: p)

        case .colorRange:
            return colorRangeMask(source: source, extent: extent, params: p)
        }

        return CIImage(color: .white).cropped(to: extent)
    }

    /// Rasterises a rectangle or ellipse into a greyscale CGContext then wraps as CIImage.
    nonisolated private static func shapesMask(_ mask: LayerMask, extent: CGRect,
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

    /// Rasterises freehand brush strokes into an 8-bit greyscale mask.
    /// White pixels reveal the correction layer; black pixels keep the current composite.
    nonisolated private static func brushMask(_ strokes: [BrushMaskStroke], extent: CGRect) -> CIImage {
        let iw = max(1, Int(extent.width))
        let ih = max(1, Int(extent.height))
        guard !strokes.isEmpty else {
            return CIImage(color: .black).cropped(to: extent)
        }

        var px = [UInt8](repeating: 0, count: iw * ih)
        let longestDimension = max(extent.width, extent.height)

        for stroke in strokes where !stroke.points.isEmpty {
            let radius = max(0.5, CGFloat(stroke.brushSize) * longestDimension * 0.5)
            let opacity = CGFloat(max(0.0, min(1.0, stroke.opacity)))
            let hardness = CGFloat(max(0.0, min(1.0, stroke.hardness)))
            guard opacity > 0 else { continue }

            let points = stroke.points.map { point in
                CGPoint(
                    x: point.x * extent.width,
                    y: (1 - point.y) * extent.height
                )
            }

            if points.count == 1 {
                stampBrush(center: points[0], radius: radius, opacity: opacity,
                           hardness: hardness, isErasing: stroke.isErasing,
                           pixels: &px, width: iw, height: ih)
            } else {
                for i in 1..<points.count {
                    strokeSegment(from: points[i - 1], to: points[i], radius: radius,
                                  opacity: opacity, hardness: hardness,
                                  isErasing: stroke.isErasing,
                                  pixels: &px, width: iw, height: ih)
                }
            }
        }

        let cs = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(data: &px, width: iw, height: ih,
                                  bitsPerComponent: 8, bytesPerRow: iw,
                                  space: cs, bitmapInfo: 0),
              let cgMask = ctx.makeImage() else {
            return CIImage(color: .black).cropped(to: extent)
        }

        return CIImage(cgImage: cgMask)
            .transformed(by: CGAffineTransform(translationX: extent.minX, y: extent.minY))
            .cropped(to: extent)
    }

    nonisolated private static func stampBrush(center: CGPoint, radius: CGFloat, opacity: CGFloat,
                                   hardness: CGFloat, isErasing: Bool,
                                   pixels: inout [UInt8], width: Int, height: Int) {
        let minX = max(0, Int(floor(center.x - radius)))
        let maxX = min(width - 1, Int(ceil(center.x + radius)))
        let minY = max(0, Int(floor(center.y - radius)))
        let maxY = min(height - 1, Int(ceil(center.y + radius)))
        guard minX <= maxX, minY <= maxY else { return }

        for y in minY...maxY {
            for x in minX...maxX {
                let pixelCenter = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                let distance = hypot(pixelCenter.x - center.x, pixelCenter.y - center.y)
                let coverage = brushCoverage(distance: distance, radius: radius,
                                             opacity: opacity, hardness: hardness)
                if coverage > 0 {
                    compositeBrushCoverage(coverage, isErasing: isErasing,
                                           pixels: &pixels, index: y * width + x)
                }
            }
        }
    }

    nonisolated private static func strokeSegment(from a: CGPoint, to b: CGPoint, radius: CGFloat,
                                      opacity: CGFloat, hardness: CGFloat, isErasing: Bool,
                                      pixels: inout [UInt8], width: Int, height: Int) {
        let minX = max(0, Int(floor(min(a.x, b.x) - radius)))
        let maxX = min(width - 1, Int(ceil(max(a.x, b.x) + radius)))
        let minY = max(0, Int(floor(min(a.y, b.y) - radius)))
        let maxY = min(height - 1, Int(ceil(max(a.y, b.y) + radius)))
        guard minX <= maxX, minY <= maxY else { return }

        let segment = CGPoint(x: b.x - a.x, y: b.y - a.y)
        let lengthSquared = segment.x * segment.x + segment.y * segment.y

        for y in minY...maxY {
            for x in minX...maxX {
                let pixelCenter = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                let t: CGFloat
                if lengthSquared > 0 {
                    let projected = ((pixelCenter.x - a.x) * segment.x + (pixelCenter.y - a.y) * segment.y) / lengthSquared
                    t = max(0, min(1, projected))
                } else {
                    t = 0
                }

                let closest = CGPoint(x: a.x + segment.x * t, y: a.y + segment.y * t)
                let distance = hypot(pixelCenter.x - closest.x, pixelCenter.y - closest.y)
                let coverage = brushCoverage(distance: distance, radius: radius,
                                             opacity: opacity, hardness: hardness)
                if coverage > 0 {
                    compositeBrushCoverage(coverage, isErasing: isErasing,
                                           pixels: &pixels, index: y * width + x)
                }
            }
        }
    }

    nonisolated private static func brushCoverage(distance: CGFloat, radius: CGFloat,
                                      opacity: CGFloat, hardness: CGFloat) -> CGFloat {
        guard distance < radius else { return 0 }
        let hardRadius = radius * hardness
        if distance <= hardRadius || hardRadius >= radius {
            return opacity
        }
        let featherWidth = max(0.001, radius - hardRadius)
        let falloff = 1 - ((distance - hardRadius) / featherWidth)
        return opacity * max(0, min(1, falloff))
    }

    nonisolated private static func compositeBrushCoverage(_ coverage: CGFloat, isErasing: Bool,
                                               pixels: inout [UInt8], index: Int) {
        let current = CGFloat(pixels[index]) / 255
        let next: CGFloat
        if isErasing {
            next = current * (1 - coverage)
        } else {
            next = current + (1 - current) * coverage
        }
        pixels[index] = UInt8(max(0, min(255, Int(round(next * 255)))))
    }

    nonisolated private static func luminanceRangeMask(source: CIImage, extent: CGRect, params: MaskParameters) -> CIImage {
        let minL = CGFloat(max(0.0, min(1.0, min(params.luminanceMin, params.luminanceMax))))
        let maxL = CGFloat(max(0.0, min(1.0, max(params.luminanceMin, params.luminanceMax))))
        if minL <= 0.0, maxL >= 1.0 {
            return CIImage(color: .white).cropped(to: extent)
        }

        let softness = CGFloat(max(0.001, min(0.5, params.feather)))
        let kernel = CIColorKernel(source:
            """
            kernel vec4 luminanceRange(__sample pixel, float minL, float maxL, float softness)
            {
                float luma = dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722));
                float low = smoothstep(minL - softness, minL + softness, luma);
                float high = 1.0 - smoothstep(maxL - softness, maxL + softness, luma);
                float mask = clamp(low * high, 0.0, 1.0);
                return vec4(mask, mask, mask, 1.0);
            }
            """
        )

        return kernel?.apply(extent: extent, arguments: [source, minL, maxL, softness])?
            .cropped(to: extent)
            ?? CIImage(color: .white).cropped(to: extent)
    }

    nonisolated private static func colorRangeMask(source: CIImage, extent: CGRect, params: MaskParameters) -> CIImage {
        let tolerance = CGFloat(max(0.0, min(1.75, params.colorTolerance)))
        if tolerance >= 1.75 {
            return CIImage(color: .white).cropped(to: extent)
        }

        let target = CIVector(
            x: CGFloat(max(0.0, min(1.0, params.targetRed))),
            y: CGFloat(max(0.0, min(1.0, params.targetGreen))),
            z: CGFloat(max(0.0, min(1.0, params.targetBlue)))
        )
        let softness = CGFloat(max(0.001, min(0.5, params.feather)))
        let kernel = CIColorKernel(source:
            """
            kernel vec4 colorRange(__sample pixel, vec3 target, float tolerance, float softness)
            {
                float distanceFromTarget = distance(pixel.rgb, target);
                float mask = 1.0 - smoothstep(max(0.0, tolerance - softness), tolerance + softness, distanceFromTarget);
                mask = clamp(mask, 0.0, 1.0);
                return vec4(mask, mask, mask, 1.0);
            }
            """
        )

        return kernel?.apply(extent: extent, arguments: [source, target, tolerance, softness])?
            .cropped(to: extent)
            ?? CIImage(color: .white).cropped(to: extent)
    }
}
