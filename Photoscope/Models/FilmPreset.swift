//
//  FilmPreset.swift
//  Photoscope
//
//  Film emulation presets with parametric controls.

import Foundation

/// Represents a film stock emulation preset
struct FilmPreset: Identifiable, Codable, Equatable {
    var id: UUID // Changed to var to allow custom initializer to set it for factory presets
    var name: String
    var description: String?

    // Film emulation parameters
    var filmFade: Double           // Shadow lift: 0 … 1
    var filmContrast: Double       // -1 … 1 (crushed blacks vs lifted shadows)
    var filmWarmth: Double         // -1 … 1 (cool to warm)
    var filmSaturation: Double     // -1 … 1 (desaturate to oversaturate)
    var filmTint: Double           // -1 … 1 (green to magenta)
    var filmHalation: Double       // 0 … 1 (highlight glow intensity)
    var filmHalationRadius: Double // 0 … 20 (spread)
    var profileIntensity: Double   // 0 … 1
    var splitToneShadows: Double   // -1 … 1 (cool to warm)
    var splitToneHighlights: Double// -1 … 1 (cool to warm)
    
    var grainAmount: Double        // 0 … 1
    var grainSize: Double          // 0.5 … 3

    var colorProfile: FilmColorProfile = .neutral
    var tonePreset: TonePreset = .neutral

    var createdDate: Date = Date()
    var lastUsedDate: Date?

    init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        filmFade: Double = 0,
        filmContrast: Double = 0,
        filmWarmth: Double = 0,
        filmSaturation: Double = 0,
        filmTint: Double = 0,
        filmHalation: Double = 0,
        filmHalationRadius: Double = 10,
        profileIntensity: Double = 1.0,
        splitToneShadows: Double = 0,
        splitToneHighlights: Double = 0,
        grainAmount: Double = 0,
        grainSize: Double = 1.0,
        colorProfile: FilmColorProfile = .neutral,
        tonePreset: TonePreset = .neutral
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.filmFade = filmFade
        self.filmContrast = filmContrast
        self.filmWarmth = filmWarmth
        self.filmSaturation = filmSaturation
        self.filmTint = filmTint
        self.filmHalation = filmHalation
        self.filmHalationRadius = filmHalationRadius
        self.profileIntensity = profileIntensity
        self.splitToneShadows = splitToneShadows
        self.splitToneHighlights = splitToneHighlights
        self.grainAmount = grainAmount
        self.grainSize = grainSize
        self.colorProfile = colorProfile
        self.tonePreset = tonePreset
        self.createdDate = Date()
    }

    /// Apply preset parameters to FXSettings
    func apply(to fxSettings: inout FXSettings) {
        fxSettings.filmFade = filmFade
        fxSettings.filmContrast = filmContrast
        fxSettings.filmWarmth = filmWarmth
        fxSettings.filmSaturation = filmSaturation
        fxSettings.filmTint = filmTint
        fxSettings.filmHalation = filmHalation
        fxSettings.filmHalationRadius = filmHalationRadius
        fxSettings.profileIntensity = profileIntensity
        fxSettings.splitToneShadows = splitToneShadows
        fxSettings.splitToneHighlights = splitToneHighlights
        fxSettings.grainAmount = grainAmount
        fxSettings.grainSize = grainSize
        fxSettings.filmColorProfile = colorProfile
        fxSettings.filmTonePreset = tonePreset
    }
}

/// Film color science profiles
enum FilmColorProfile: String, Codable, CaseIterable {
    case neutral           // No specific color shift
    case kodakPortra       // Warm, magenta-shifted, flattering
    case fujiVelvia        // Cool, vibrant, saturated
    case kodakGold         // Warm, yellow-biased, lifted
    case blackAndWhiteTriX // High contrast, neutral, grainy
    case kodakEktar        // Vivid, warm, high saturation
    case fujiProvia        // Neutral slide, realistic, slightly cool
    case ilfordHP5         // Classic B&W, moderate contrast, wide latitude
    case cinestill800T     // Tungsten balanced, cool shadows, halation
    case agfaVista         // Punchy red/green contrast, warm highlights
    case polaroid600       // Faded, magenta/green color shifts, lifted blacks

    var displayName: String {
        switch self {
        case .neutral: return "Neutral"
        case .kodakPortra: return "Kodak Portra"
        case .fujiVelvia: return "Fuji Velvia"
        case .kodakGold: return "Kodak Gold"
        case .blackAndWhiteTriX: return "Tri-X B&W"
        case .kodakEktar: return "Kodak Ektar"
        case .fujiProvia: return "Fuji Provia"
        case .ilfordHP5: return "Ilford HP5"
        case .cinestill800T: return "CineStill 800T"
        case .agfaVista: return "Agfa Vista"
        case .polaroid600: return "Polaroid 600"
        }
    }

    var description: String {
        switch self {
        case .neutral:
            return "No color shift"
        case .kodakPortra:
            return "Warm, magenta, flattering skin tones"
        case .fujiVelvia:
            return "Cool, vibrant, punchy colors"
        case .kodakGold:
            return "Warm, yellow, lifted and dreamy"
        case .blackAndWhiteTriX:
            return "High contrast black & white"
        case .kodakEktar:
            return "High saturation, warm reds and yellows"
        case .fujiProvia:
            return "Natural, slightly cool with accurate skin tones"
        case .ilfordHP5:
            return "Classic monochrome, moderate contrast"
        case .cinestill800T:
            return "Cool shadows, tungsten balance, rich tones"
        case .agfaVista:
            return "Punchy contrast, strong reds and greens"
        case .polaroid600:
            return "Vintage shifts, magenta highlights, green shadows"
        }
    }
}

/// Tone curve presets for film emulation
enum TonePreset: String, Codable, CaseIterable {
    case neutral       // No tone curve adjustment
    case portraLift    // Lifted shadows, gentle S-curve
    case velviaCrush   // Crushed blacks, high contrast S-curve
    case goldFlat      // Flat, lifted shadows, minimal contrast
    case ektarPunch    // High contrast, deep blacks
    case proviaVivid   // Bright highlights, vibrant midtones
    case hp5Linear     // Linear with gentle roll-off
    case cinestillGlow // Lifted shadows, soft highlight roll-off
    case fadedVintage  // Heavily lifted shadows, compressed highlights

    var displayName: String {
        switch self {
        case .neutral: return "Neutral"
        case .portraLift: return "Portra Lift"
        case .velviaCrush: return "Velvia Crush"
        case .goldFlat: return "Gold Flat"
        case .ektarPunch: return "Ektar Punch"
        case .proviaVivid: return "Provia Vivid"
        case .hp5Linear: return "HP5 Linear"
        case .cinestillGlow: return "CineStill Glow"
        case .fadedVintage: return "Faded Vintage"
        }
    }
}
