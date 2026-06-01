//
//  ImageProcessor+Transform.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    // MARK: - Transform pipeline

    nonisolated static func applyTransform(_ t: TransformSettings, to img: CIImage) -> CIImage {
        var result = img

        // Flip H (mirror left–right)
        if t.flipH {
            let w = result.extent.width
            result = result.transformed(
                by: CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -w, y: 0))
        }

        // Flip V (mirror top–bottom)
        if t.flipV {
            let h = result.extent.height
            result = result.transformed(
                by: CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: 0, y: -h))
        }

        // Rotation around image centre
        let deg = t.totalRotation
        if deg != 0 {
            let angle = CGFloat(deg) * .pi / 180
            let cx    = result.extent.midX
            let cy    = result.extent.midY
            let xf    = CGAffineTransform(translationX: cx, y: cy)
                            .rotated(by: angle)
                            .translatedBy(x: -cx, y: -cy)
            result = result.transformed(by: xf)
        }

        // Crop edges (values are percentages 0–49, applied to original source extent)
        if t.cropTop > 0 || t.cropBottom > 0 || t.cropLeft > 0 || t.cropRight > 0 {
            let e   = img.extent           // use original so crop is stable after flip/rotate
            let l   = CGFloat(t.cropLeft   / 100)
            let r   = CGFloat(t.cropRight  / 100)
            let bot = CGFloat(t.cropBottom / 100)  // CI origin = bottom
            let top = CGFloat(t.cropTop    / 100)  // reduces height from the top
            let cropRect = CGRect(
                x:      e.minX + e.width  * l,
                y:      e.minY + e.height * bot,
                width:  e.width  * max(0.01, 1 - l   - r),
                height: e.height * max(0.01, 1 - bot - top)
            )
            result = result.cropped(to: cropRect)
        }

        return result
    }

    /// Apply only transform operations (flip, rotate, crop) to a CIImage.
    /// Returns intermediate CGImage useful for before/after comparisons showing composition impact.
    nonisolated static func applyTransformsOnly(_ transforms: TransformSettings, to source: CIImage) -> CGImage? {
        let transformed = applyTransform(transforms, to: source)

        // Convert back to CGImage for display (using current ciContext settings)
        return ciContext.createCGImage(transformed, from: transformed.extent)
    }


}
