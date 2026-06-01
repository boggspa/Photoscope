//
//  ImageProcessor+CameraProfile.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    // MARK: - Camera Profile

    /// Apply camera color profile (color matrix from DCP file)
    ///
    /// - Parameters:
    ///   - profile: CameraProfile containing color matrices
    ///   - strength: Multiplier for color matrix blending (0.0-1.0)
    ///   - image: CIImage to apply profile to
    /// - Returns: CIImage with camera profile applied
    nonisolated static func applyCameraProfile(_ profile: CameraProfile, strength: Double, to image: CIImage) -> CIImage {
        guard let matrix = profile.colorMatrix1, matrix.count == 9 else { return image }

        var result = image
        let s = CGFloat(strength)

        // Apply color matrix via CIColorMatrix filter
        if let f = CIFilter(name: "CIColorMatrix") {
            f.setValue(result, forKey: kCIInputImageKey)

            // Matrix is 3×3 in row-major order: [r0 r1 r2 g0 g1 g2 b0 b1 b2].
            // Blend every coefficient against identity so strength 0 is truly neutral.
            func blended(_ value: Double, identity: CGFloat) -> CGFloat {
                identity + (CGFloat(value) - identity) * s
            }

            let rVector = CIVector(x: blended(matrix[0], identity: 1),
                                   y: blended(matrix[1], identity: 0),
                                   z: blended(matrix[2], identity: 0),
                                   w: 0)
            let gVector = CIVector(x: blended(matrix[3], identity: 0),
                                   y: blended(matrix[4], identity: 1),
                                   z: blended(matrix[5], identity: 0),
                                   w: 0)
            let bVector = CIVector(x: blended(matrix[6], identity: 0),
                                   y: blended(matrix[7], identity: 0),
                                   z: blended(matrix[8], identity: 1),
                                   w: 0)
            let aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

            f.setValue(rVector, forKey: "inputRVector")
            f.setValue(gVector, forKey: "inputGVector")
            f.setValue(bVector, forKey: "inputBVector")
            f.setValue(aVector, forKey: "inputAVector")

            if let o = f.outputImage { result = o }
        }

        return result
    }


}
