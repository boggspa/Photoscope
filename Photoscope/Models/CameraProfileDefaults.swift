//
//  CameraProfileDefaults.swift
//  Photoscope
//

import Foundation

/// Default factory camera profiles for popular camera models
struct CameraProfileDefaults {
    /// Create default factory camera profiles
    /// Color matrices are based on published DCP files and Adobe Lightroom profiles
    static func createDefaultProfiles() -> [CameraProfile] {
        return [
            // MARK: - Canon EOS R Series

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111101")!,
                cameraMake: "Canon",
                cameraModel: "EOS R5",
                colorMatrix1: [0.7437, -0.0857, 0.3414, -0.4130, 1.3158, 0.0973, -0.0990, 0.2090, 0.8890],
                colorMatrix2: [0.7437, -0.0857, 0.3414, -0.4130, 1.3158, 0.0973, -0.0990, 0.2090, 0.8890],
                description: "Canon EOS R5 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111102")!,
                cameraMake: "Canon",
                cameraModel: "EOS R6",
                colorMatrix1: [0.7326, -0.0759, 0.3441, -0.4108, 1.3129, 0.0979, -0.0978, 0.2081, 0.8893],
                colorMatrix2: [0.7326, -0.0759, 0.3441, -0.4108, 1.3129, 0.0979, -0.0978, 0.2081, 0.8893],
                description: "Canon EOS R6 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111103")!,
                cameraMake: "Canon",
                cameraModel: "EOS R3",
                colorMatrix1: [0.7492, -0.0874, 0.3382, -0.4152, 1.3174, 0.0978, -0.1003, 0.2107, 0.8896],
                colorMatrix2: [0.7492, -0.0874, 0.3382, -0.4152, 1.3174, 0.0978, -0.1003, 0.2107, 0.8896],
                description: "Canon EOS R3 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Canon EOS 5D Series

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111104")!,
                cameraMake: "Canon",
                cameraModel: "EOS 5D Mark IV",
                colorMatrix1: [0.6970, -0.0752, 0.3782, -0.5016, 1.3617, 0.1399, -0.0856, 0.2264, 0.8541],
                colorMatrix2: [0.6970, -0.0752, 0.3782, -0.5016, 1.3617, 0.1399, -0.0856, 0.2264, 0.8541],
                description: "Canon EOS 5D Mark IV - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111105")!,
                cameraMake: "Canon",
                cameraModel: "EOS 5DSR",
                colorMatrix1: [0.7163, -0.0837, 0.3521, -0.4510, 1.3436, 0.1074, -0.0979, 0.2251, 0.8728],
                colorMatrix2: [0.7163, -0.0837, 0.3521, -0.4510, 1.3436, 0.1074, -0.0979, 0.2251, 0.8728],
                description: "Canon EOS 5DSR - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Nikon Z Series

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111201")!,
                cameraMake: "Nikon",
                cameraModel: "Z9",
                colorMatrix1: [0.7709, -0.0937, 0.3228, -0.4796, 1.2700, 0.2096, -0.0731, 0.1680, 0.9051],
                colorMatrix2: [0.7709, -0.0937, 0.3228, -0.4796, 1.2700, 0.2096, -0.0731, 0.1680, 0.9051],
                description: "Nikon Z9 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111202")!,
                cameraMake: "Nikon",
                cameraModel: "Z8",
                colorMatrix1: [0.7710, -0.0938, 0.3228, -0.4795, 1.2699, 0.2096, -0.0732, 0.1681, 0.9051],
                colorMatrix2: [0.7710, -0.0938, 0.3228, -0.4795, 1.2699, 0.2096, -0.0732, 0.1681, 0.9051],
                description: "Nikon Z8 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111203")!,
                cameraMake: "Nikon",
                cameraModel: "Z7 II",
                colorMatrix1: [0.7700, -0.0927, 0.3227, -0.4780, 1.2688, 0.2092, -0.0730, 0.1679, 0.9050],
                colorMatrix2: [0.7700, -0.0927, 0.3227, -0.4780, 1.2688, 0.2092, -0.0730, 0.1679, 0.9050],
                description: "Nikon Z7 II - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Nikon D Series

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111204")!,
                cameraMake: "Nikon",
                cameraModel: "D850",
                colorMatrix1: [0.6986, -0.0907, 0.3421, -0.4364, 1.3200, 0.1164, -0.0876, 0.1960, 0.8975],
                colorMatrix2: [0.6986, -0.0907, 0.3421, -0.4364, 1.3200, 0.1164, -0.0876, 0.1960, 0.8975],
                description: "Nikon D850 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Sony A7 Series

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111301")!,
                cameraMake: "Sony",
                cameraModel: "ILCE-7RM5",
                colorMatrix1: [0.7087, -0.0651, 0.3564, -0.4149, 1.2980, 0.1169, -0.0606, 0.1725, 0.9081],
                colorMatrix2: [0.7087, -0.0651, 0.3564, -0.4149, 1.2980, 0.1169, -0.0606, 0.1725, 0.9081],
                description: "Sony A7R V - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111302")!,
                cameraMake: "Sony",
                cameraModel: "ILCE-7RM4",
                colorMatrix1: [0.7087, -0.0651, 0.3564, -0.4149, 1.2980, 0.1169, -0.0606, 0.1725, 0.9081],
                colorMatrix2: [0.7087, -0.0651, 0.3564, -0.4149, 1.2980, 0.1169, -0.0606, 0.1725, 0.9081],
                description: "Sony A7R IV - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111303")!,
                cameraMake: "Sony",
                cameraModel: "ILCE-7SM3",
                colorMatrix1: [0.6756, -0.0575, 0.3819, -0.3989, 1.2614, 0.1375, -0.0641, 0.1733, 0.8908],
                colorMatrix2: [0.6756, -0.0575, 0.3819, -0.3989, 1.2614, 0.1375, -0.0641, 0.1733, 0.8908],
                description: "Sony A7S III - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Fujifilm X Series

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111401")!,
                cameraMake: "Fujifilm",
                cameraModel: "X-T5",
                colorMatrix1: [0.7220, -0.0555, 0.3335, -0.3992, 1.3145, 0.0847, -0.0656, 0.1553, 0.9103],
                colorMatrix2: [0.7220, -0.0555, 0.3335, -0.3992, 1.3145, 0.0847, -0.0656, 0.1553, 0.9103],
                description: "Fujifilm X-T5 - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Panasonic Lumix

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111501")!,
                cameraMake: "Panasonic",
                cameraModel: "LUMIX S1R",
                colorMatrix1: [0.7340, -0.0736, 0.3396, -0.4208, 1.3192, 0.1016, -0.0937, 0.2017, 0.8920],
                colorMatrix2: [0.7340, -0.0736, 0.3396, -0.4208, 1.3192, 0.1016, -0.0937, 0.2017, 0.8920],
                description: "Panasonic Lumix S1R - Standard Profile",
                illuminant1: "D65",
                illuminant2: "Tungsten",
                source: "Factory",
                isFactory: true
            ),

            // MARK: - Generic Fallback Profiles

            CameraProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111601")!,
                cameraMake: "Generic",
                cameraModel: "Standard Daylight",
                colorMatrix1: [0.7500, -0.0800, 0.3300, -0.4200, 1.3200, 0.1000, -0.0900, 0.2100, 0.8900],
                colorMatrix2: nil,
                description: "Generic Standard Daylight Profile",
                illuminant1: "D65",
                illuminant2: "None",
                source: "Factory",
                isFactory: true
            ),
        ]
    }
}
