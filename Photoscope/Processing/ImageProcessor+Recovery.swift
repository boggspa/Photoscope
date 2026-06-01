//
//  ImageProcessor+Recovery.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    // MARK: - Recovery Curve Interpolation

    /// Interpolate a recovery curve value at a specific X position.
    nonisolated static func interpolateRecoveryCurve(
        _ curve: [(x: Float, y: Float)],
        at x: Float
    ) -> Float {
        guard !curve.isEmpty else { return x }

        // Sort curve points by X
        let sorted = curve.sorted { $0.x < $1.x }

        // Handle edge cases
        if x <= sorted.first!.x { return sorted.first!.y }
        if x >= sorted.last!.x { return sorted.last!.y }

        // Find bracketing points
        for i in 0..<(sorted.count - 1) {
            let p0 = sorted[i]
            let p1 = sorted[i + 1]

            if p0.x <= x && x <= p1.x {
                // Linear interpolation
                let t = (x - p0.x) / (p1.x - p0.x)
                return p0.y + t * (p1.y - p0.y)
            }
        }

        return x
    }


}
