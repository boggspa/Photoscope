//
//  FilmPresetDefaults.swift
//  Photoscope
//
//  Built-in factory film presets.

import Foundation

struct FilmPresetDefaults {
    static let factories: [FilmPreset] = [
        // MARK: - Original Factory Presets (DO NOT CHANGE EXCEPT ADDING HARDCODED ID)
        FilmPreset(
            id: UUID(uuidString: "A1B2C3D4-E5F6-4A1B-8C9D-0E1F2A3B4C01")!,
            name: "Kodak Portra 400",
            description: "Warm, flattering skin tones, lifted shadows, creamy highlights",
            filmFade: 0.35,
            filmContrast: -0.15,
            filmWarmth: 0.3,
            filmSaturation: -0.08,
            grainAmount: 0.12,
            grainSize: 1.1,
            colorProfile: .kodakPortra,
            tonePreset: .portraLift
        ),

        FilmPreset(
            id: UUID(uuidString: "A1B2C3D4-E5F6-4A1B-8C9D-0E1F2A3B4C02")!,
            name: "Fuji Velvia",
            description: "Vibrant, saturated, crushed blacks, punchy and intense",
            filmFade: 0,
            filmContrast: 0.55,
            filmWarmth: -0.2,
            filmSaturation: 0.35,
            grainAmount: 0.08,
            grainSize: 0.9,
            colorProfile: .fujiVelvia,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "A1B2C3D4-E5F6-4A1B-8C9D-0E1F2A3B4C03")!,
            name: "Kodak Gold",
            description: "Warm yellow bias, lifted and forgiving, dreamy quality",
            filmFade: 0.3,
            filmContrast: -0.1,
            filmWarmth: 0.45,
            filmSaturation: -0.05,
            grainAmount: 0.1,
            grainSize: 1.0,
            colorProfile: .kodakGold,
            tonePreset: .goldFlat
        ),

        FilmPreset(
            id: UUID(uuidString: "A1B2C3D4-E5F6-4A1B-8C9D-0E1F2A3B4C04")!,
            name: "Tri-X Black & White",
            description: "High contrast, bold blacks, fine grainy texture",
            filmFade: 0,
            filmContrast: 0.45,
            filmWarmth: 0,
            filmSaturation: -1.0,
            grainAmount: 0.25,
            grainSize: 1.4,
            colorProfile: .blackAndWhiteTriX,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "A1B2C3D4-E5F6-4A1B-8C9D-0E1F2A3B4C05")!,
            name: "Subtle Film Look",
            description: "Gentle warmth, minimal grain, refined appearance",
            filmFade: 0.1,
            filmContrast: 0.05,
            filmWarmth: 0.15,
            filmSaturation: -0.03,
            grainAmount: 0.03,
            grainSize: 0.8,
            colorProfile: .neutral,
            tonePreset: .neutral
        ),

        FilmPreset(
            id: UUID(uuidString: "A1B2C3D4-E5F6-4A1B-8C9D-0E1F2A3B4C06")!,
            name: "Expired Film",
            description: "Faded colors, warm cast, lifted shadows, vintage feel",
            filmFade: 0.5,
            filmContrast: -0.3,
            filmWarmth: 0.2,
            filmSaturation: -0.4,
            grainAmount: 0.15,
            grainSize: 1.3,
            colorProfile: .neutral,
            tonePreset: .portraLift
        ),

        // MARK: - New Expansion Factory Presets

        // Color Negative
        FilmPreset(
            id: UUID(uuidString: "B2C3D4E5-F6A1-4B8C-9D0E-1F2A3B4C5D01")!,
            name: "Kodak Ektar 100",
            description: "Ultra-vivid colors, high saturation, sharp details",
            filmFade: 0.05,
            filmContrast: 0.3,
            filmWarmth: 0.15,
            filmSaturation: 0.4,
            filmTint: 0.1, // Slight magenta/warm shift
            profileIntensity: 1.0,
            splitToneShadows: -0.05,
            splitToneHighlights: 0.1,
            grainAmount: 0.04,
            grainSize: 0.6,
            colorProfile: .kodakEktar,
            tonePreset: .ektarPunch
        ),

        FilmPreset(
            id: UUID(uuidString: "B2C3D4E5-F6A1-4B8C-9D0E-1F2A3B4C5D02")!,
            name: "Fujicolor Superia 400",
            description: "Cool greens, punchy contrast, classic consumer look",
            filmFade: 0.1,
            filmContrast: 0.25,
            filmWarmth: -0.1,
            filmSaturation: 0.15,
            filmTint: -0.2, // Green shift typical of Fuji
            profileIntensity: 0.85,
            grainAmount: 0.15,
            grainSize: 1.0,
            colorProfile: .neutral,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "B2C3D4E5-F6A1-4B8C-9D0E-1F2A3B4C5D03")!,
            name: "Agfa Vista 200",
            description: "Bold reds, warm highlights, nostalgic saturation",
            filmFade: 0.15,
            filmContrast: 0.2,
            filmWarmth: 0.25,
            filmSaturation: 0.3,
            filmTint: 0.05,
            profileIntensity: 1.0,
            grainAmount: 0.1,
            grainSize: 1.1,
            colorProfile: .agfaVista,
            tonePreset: .ektarPunch
        ),

        // Slide Film
        FilmPreset(
            id: UUID(uuidString: "C3D4E5F6-A1B2-4C9D-0E1F-2A3B4C5D6E01")!,
            name: "Fuji Provia 100F",
            description: "Realistic colors, moderate contrast, extremely fine grain",
            filmFade: 0.0,
            filmContrast: 0.15,
            filmWarmth: -0.05,
            filmSaturation: 0.1,
            filmTint: -0.05,
            profileIntensity: 1.0,
            grainAmount: 0.02,
            grainSize: 0.5,
            colorProfile: .fujiProvia,
            tonePreset: .proviaVivid
        ),

        FilmPreset(
            id: UUID(uuidString: "C3D4E5F6-A1B2-4C9D-0E1F-2A3B4C5D6E02")!,
            name: "Kodak E100",
            description: "Clean whites, cool shadows, neutral reproduction",
            filmFade: 0.0,
            filmContrast: 0.2,
            filmWarmth: -0.1,
            filmSaturation: 0.2,
            filmTint: 0.0,
            profileIntensity: 0.9,
            splitToneShadows: -0.1, // Cool shadows
            splitToneHighlights: 0.05,
            grainAmount: 0.03,
            grainSize: 0.6,
            colorProfile: .neutral,
            tonePreset: .proviaVivid
        ),

        // Black & White Expansion
        FilmPreset(
            id: UUID(uuidString: "D4E5F6A1-B2C3-4D0E-1F2A-3B4C5D6E7F01")!,
            name: "Ilford HP5 Plus 400",
            description: "Classic B&W, wide dynamic range, pleasing grain",
            filmFade: 0.1,
            filmContrast: 0.15,
            filmWarmth: 0,
            filmSaturation: -1.0,
            filmTint: 0,
            profileIntensity: 1.0,
            grainAmount: 0.18,
            grainSize: 1.2,
            colorProfile: .ilfordHP5,
            tonePreset: .hp5Linear
        ),

        FilmPreset(
            id: UUID(uuidString: "D4E5F6A1-B2C3-4D0E-1F2A-3B4C5D6E7F02")!,
            name: "Kodak T-Max 400",
            description: "Modern B&W, deep blacks, sharp structure",
            filmFade: 0.0,
            filmContrast: 0.35,
            filmWarmth: 0,
            filmSaturation: -1.0,
            filmTint: 0,
            profileIntensity: 0.8,
            grainAmount: 0.12,
            grainSize: 0.8,
            colorProfile: .neutral,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "D4E5F6A1-B2C3-4D0E-1F2A-3B4C5D6E7F03")!,
            name: "Fuji Acros 100",
            description: "Silky midtones, rich contrast, extremely fine grain",
            filmFade: 0.0,
            filmContrast: 0.25,
            filmWarmth: 0,
            filmSaturation: -1.0,
            filmTint: 0,
            profileIntensity: 1.0,
            grainAmount: 0.05,
            grainSize: 0.6,
            colorProfile: .ilfordHP5,
            tonePreset: .hp5Linear
        ),

        // Cinematic & Special
        FilmPreset(
            id: UUID(uuidString: "E5F6A1B2-C3D4-4E1F-2A3B-4C5D6E7F8A01")!,
            name: "CineStill 800T",
            description: "Tungsten balanced, glowing red highlights, cool shadows",
            filmFade: 0.2,
            filmContrast: 0.1,
            filmWarmth: -0.3, // Cool overall
            filmSaturation: 0.1,
            filmTint: -0.1,
            filmHalation: 0.85, // Strong halation
            filmHalationRadius: 15,
            profileIntensity: 1.0,
            splitToneShadows: -0.2, // Blue shadows
            splitToneHighlights: 0.1, // Warm highlights
            grainAmount: 0.2,
            grainSize: 1.3,
            colorProfile: .cinestill800T,
            tonePreset: .cinestillGlow
        ),

        FilmPreset(
            id: UUID(uuidString: "E5F6A1B2-C3D4-4E1F-2A3B-4C5D6E7F8A02")!,
            name: "Kodak Vision3 500T",
            description: "Motion picture film, wide latitude, muted highlights",
            filmFade: 0.25,
            filmContrast: -0.1,
            filmWarmth: -0.15,
            filmSaturation: -0.1,
            filmTint: 0.0,
            filmHalation: 0.3,
            filmHalationRadius: 8,
            profileIntensity: 0.9,
            grainAmount: 0.18,
            grainSize: 1.1,
            colorProfile: .neutral,
            tonePreset: .cinestillGlow
        ),

        FilmPreset(
            id: UUID(uuidString: "E5F6A1B2-C3D4-4E1F-2A3B-4C5D6E7F8A03")!,
            name: "Bleach Bypass",
            description: "Desaturated, extremely high contrast, gritty cinematic look",
            filmFade: 0.0,
            filmContrast: 0.7,
            filmWarmth: 0.0,
            filmSaturation: -0.6,
            filmTint: 0.1,
            filmHalation: 0.1,
            profileIntensity: 0.5,
            grainAmount: 0.25,
            grainSize: 1.5,
            colorProfile: .neutral,
            tonePreset: .velviaCrush
        ),

        // Instant / Vintage
        FilmPreset(
            id: UUID(uuidString: "F6A1B2C3-D4E5-4F2A-3B4C-5D6E7F8A9B01")!,
            name: "Polaroid 600",
            description: "Washed out blacks, magenta highlights, green shadows",
            filmFade: 0.6,
            filmContrast: -0.2,
            filmWarmth: 0.2,
            filmSaturation: -0.2,
            filmTint: 0.3, // Magenta shift
            filmHalation: 0.4,
            filmHalationRadius: 20,
            profileIntensity: 1.0,
            splitToneShadows: -0.3, // Greenish shadows
            splitToneHighlights: 0.3, // Magenta highlights
            grainAmount: 0.15,
            grainSize: 1.4,
            colorProfile: .polaroid600,
            tonePreset: .fadedVintage
        ),

        FilmPreset(
            id: UUID(uuidString: "F6A1B2C3-D4E5-4F2A-3B4C-5D6E7F8A9B02")!,
            name: "Instax Mini",
            description: "Bright highlights, deep contrasty shadows, cool bias",
            filmFade: 0.1,
            filmContrast: 0.4,
            filmWarmth: -0.1,
            filmSaturation: 0.1,
            filmTint: -0.1,
            filmHalation: 0.5,
            filmHalationRadius: 10,
            profileIntensity: 0.9,
            grainAmount: 0.05,
            grainSize: 1.0,
            colorProfile: .neutral,
            tonePreset: .ektarPunch
        ),

        FilmPreset(
            id: UUID(uuidString: "F6A1B2C3-D4E5-4F2A-3B4C-5D6E7F8A9B03")!,
            name: "Heavily Expired",
            description: "Extreme color shifts, murky shadows, very grainy",
            filmFade: 0.8,
            filmContrast: -0.4,
            filmWarmth: 0.5,
            filmSaturation: -0.5,
            filmTint: -0.4, // Strong green cast
            filmHalation: 0.2,
            filmHalationRadius: 12,
            profileIntensity: 1.0,
            splitToneShadows: 0.4, // Warm murky shadows
            splitToneHighlights: -0.2,
            grainAmount: 0.35,
            grainSize: 2.0,
            colorProfile: .kodakGold,
            tonePreset: .fadedVintage
        ),

        // MARK: - Even More Film Stocks

        FilmPreset(
            id: UUID(uuidString: "0A1B2C3D-4E5F-6A7B-8C9D-0E1F2A3B4C5D")!,
            name: "Kodak Portra 160",
            description: "Exceptionally smooth skin tones, very fine grain, low contrast",
            filmFade: 0.1,
            filmContrast: -0.1,
            filmWarmth: 0.1,
            filmSaturation: -0.1,
            filmTint: 0.05,
            profileIntensity: 0.9,
            grainAmount: 0.04,
            grainSize: 0.7,
            colorProfile: .kodakPortra,
            tonePreset: .neutral
        ),

        FilmPreset(
            id: UUID(uuidString: "1B2C3D4E-5F6A-7B8C-9D0E-1F2A3B4C5D6E")!,
            name: "Kodak Portra 800",
            description: "Warm, magenta bias, prominent grain, lifted shadows",
            filmFade: 0.25,
            filmContrast: 0.0,
            filmWarmth: 0.2,
            filmSaturation: 0.05,
            filmTint: 0.1,
            profileIntensity: 1.0,
            splitToneShadows: 0.1,
            grainAmount: 0.18,
            grainSize: 1.2,
            colorProfile: .kodakPortra,
            tonePreset: .portraLift
        ),

        FilmPreset(
            id: UUID(uuidString: "2C3D4E5F-6A7B-8C9D-0E1F-2A3B4C5D6E7F")!,
            name: "Fuji Pro 400H",
            description: "Airy pastel greens and cyans in shadows, cool and dreamy",
            filmFade: 0.3,
            filmContrast: -0.15,
            filmWarmth: -0.1,
            filmSaturation: -0.05,
            filmTint: -0.15, // Green/Cyan shift
            profileIntensity: 0.8,
            splitToneShadows: -0.15, // Cool shadows
            splitToneHighlights: 0.05, // Warm highlights
            grainAmount: 0.12,
            grainSize: 1.0,
            colorProfile: .neutral,
            tonePreset: .portraLift
        ),

        FilmPreset(
            id: UUID(uuidString: "3D4E5F6A-7B8C-9D0E-1F2A-3B4C5D6E7F8A")!,
            name: "Kodak ColorPlus 200",
            description: "Warm, nostalgic yellow cast, slightly muddy shadows",
            filmFade: 0.15,
            filmContrast: 0.05,
            filmWarmth: 0.3,
            filmSaturation: 0.1,
            filmTint: 0.0,
            profileIntensity: 1.0,
            splitToneShadows: 0.15,
            grainAmount: 0.15,
            grainSize: 1.1,
            colorProfile: .kodakGold,
            tonePreset: .goldFlat
        ),

        FilmPreset(
            id: UUID(uuidString: "4E5F6A7B-8C9D-0E1F-2A3B-4C5D6E7F8A9B")!,
            name: "Kodak Ultramax 400",
            description: "Vibrant consumer film, punchy blues and reds",
            filmFade: 0.05,
            filmContrast: 0.2,
            filmWarmth: 0.15,
            filmSaturation: 0.25,
            filmTint: 0.0,
            profileIntensity: 0.9,
            grainAmount: 0.16,
            grainSize: 1.1,
            colorProfile: .kodakEktar,
            tonePreset: .ektarPunch
        ),

        FilmPreset(
            id: UUID(uuidString: "5F6A7B8C-9D0E-1F2A-3B4C-5D6E7F8A9B0C")!,
            name: "Ilford Delta 3200",
            description: "Ultra-fast B&W, low contrast, huge prominent grain",
            filmFade: 0.2,
            filmContrast: -0.2,
            filmWarmth: 0.0,
            filmSaturation: -1.0,
            filmTint: 0.0,
            profileIntensity: 1.0,
            grainAmount: 0.35,
            grainSize: 2.0,
            colorProfile: .ilfordHP5,
            tonePreset: .fadedVintage
        ),

        FilmPreset(
            id: UUID(uuidString: "6A7B8C9D-0E1F-2A3B-4C5D-6E7F8A9B0C1D")!,
            name: "Kodak Tri-X Pushed +2",
            description: "Harsh contrast, crushed blacks, gritty B&W street look",
            filmFade: 0.0,
            filmContrast: 0.6,
            filmWarmth: 0.0,
            filmSaturation: -1.0,
            filmTint: 0.0,
            profileIntensity: 1.0,
            grainAmount: 0.28,
            grainSize: 1.5,
            colorProfile: .blackAndWhiteTriX,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "7B8C9D0E-1F2A-3B4C-5D6E-7F8A9B0C1D2E")!,
            name: "Lomography Color 400",
            description: "High contrast, saturated, slightly warm and unpredictable",
            filmFade: 0.1,
            filmContrast: 0.3,
            filmWarmth: 0.2,
            filmSaturation: 0.3,
            filmTint: 0.1,
            profileIntensity: 1.0,
            grainAmount: 0.2,
            grainSize: 1.3,
            colorProfile: .agfaVista,
            tonePreset: .ektarPunch
        ),

        FilmPreset(
            id: UUID(uuidString: "8C9D0E1F-2A3B-4C5D-6E7F-8A9B0C1D2E3F")!,
            name: "LomoChrome Purple",
            description: "Psychedelic color shifts, purple shadows, green highlights",
            filmFade: 0.15,
            filmContrast: 0.2,
            filmWarmth: -0.1,
            filmSaturation: 0.2,
            filmTint: 0.4, // Heavy magenta
            profileIntensity: 1.0,
            splitToneShadows: 0.5, // Push towards warm/magenta
            splitToneHighlights: -0.5, // Push towards cool/green
            grainAmount: 0.18,
            grainSize: 1.2,
            colorProfile: .neutral,
            tonePreset: .cinestillGlow
        ),

        FilmPreset(
            id: UUID(uuidString: "9D0E1F2A-3B4C-5D6E-7F8A-9B0C1D2E3F4A")!,
            name: "CineStill 50D",
            description: "Daylight balanced cinematic, very fine grain, warm highlights",
            filmFade: 0.1,
            filmContrast: 0.15,
            filmWarmth: 0.1,
            filmSaturation: 0.15,
            filmTint: 0.0,
            filmHalation: 0.4,
            filmHalationRadius: 10,
            profileIntensity: 1.0,
            grainAmount: 0.04,
            grainSize: 0.5,
            colorProfile: .neutral,
            tonePreset: .proviaVivid
        ),

        FilmPreset(
            id: UUID(uuidString: "A0E1F2A3-B4C5-D6E7-F8A9-B0C1D2E3F4A5")!,
            name: "Kodak Vision3 250D",
            description: "Standard daylight cinema film, great latitude, clean colors",
            filmFade: 0.15,
            filmContrast: -0.05,
            filmWarmth: 0.05,
            filmSaturation: -0.05,
            filmTint: 0.0,
            filmHalation: 0.2,
            filmHalationRadius: 6,
            profileIntensity: 0.9,
            grainAmount: 0.12,
            grainSize: 0.9,
            colorProfile: .neutral,
            tonePreset: .cinestillGlow
        ),

        FilmPreset(
            id: UUID(uuidString: "B1F2A3B4-C5D6-E7F8-A9B0-C1D2E3F4A5B6")!,
            name: "Kodachrome 64",
            description: "Classic slide film, deep rich reds, strong contrast, vintage",
            filmFade: 0.0,
            filmContrast: 0.4,
            filmWarmth: 0.15,
            filmSaturation: 0.25,
            filmTint: 0.05,
            profileIntensity: 1.0,
            grainAmount: 0.06,
            grainSize: 0.7,
            colorProfile: .kodakEktar,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "C2A3B4C5-D6E7-F8A9-B0C1-D2E3F4A5B6C7")!,
            name: "Cross Processed (C41 in E6)",
            description: "Extreme contrast, green/yellow color cast, blown highlights",
            filmFade: 0.0,
            filmContrast: 0.8,
            filmWarmth: 0.2,
            filmSaturation: 0.4,
            filmTint: -0.3, // Green cast
            profileIntensity: 1.0,
            splitToneShadows: -0.2,
            splitToneHighlights: 0.3,
            grainAmount: 0.2,
            grainSize: 1.4,
            colorProfile: .fujiVelvia,
            tonePreset: .velviaCrush
        ),

        FilmPreset(
            id: UUID(uuidString: "D3B4C5D6-E7F8-A9B0-C1D2-E3F4A5B6C7D8")!,
            name: "Fuji FP-100C",
            description: "Peel-apart instant film, sharp, slightly cool, crushed blacks",
            filmFade: 0.05,
            filmContrast: 0.3,
            filmWarmth: -0.1,
            filmSaturation: 0.05,
            filmTint: -0.05,
            profileIntensity: 1.0,
            grainAmount: 0.03,
            grainSize: 0.6,
            colorProfile: .fujiProvia,
            tonePreset: .proviaVivid
        ),
        
        FilmPreset(
            id: UUID(uuidString: "E4C5D6E7-F8A9-B0C1-D2E3-F4A5B6C7D8E9")!,
            name: "Underexposed Film",
            description: "Muddy shadows, low contrast, washed out colors, heavy grain",
            filmFade: 0.6,
            filmContrast: -0.5,
            filmWarmth: -0.1,
            filmSaturation: -0.4,
            filmTint: -0.1,
            profileIntensity: 0.6,
            splitToneShadows: -0.1,
            grainAmount: 0.3,
            grainSize: 1.8,
            colorProfile: .neutral,
            tonePreset: .goldFlat
        ),

        FilmPreset(
            id: UUID(uuidString: "F5D6E7F8-A9B0-C1D2-E3F4-A5B6C7D8E9F0")!,
            name: "Neon Noir 800T",
            description: "Tungsten cinema stock pushed into teal shadows and magenta neon glow",
            filmFade: 0.18,
            filmContrast: 0.22,
            filmWarmth: -0.18,
            filmSaturation: 0.18,
            filmTint: 0.22,
            filmHalation: 0.48,
            filmHalationRadius: 14,
            profileIntensity: 1.0,
            splitToneShadows: -0.36,
            splitToneHighlights: 0.30,
            grainAmount: 0.22,
            grainSize: 1.25,
            colorProfile: .cinestill800T,
            tonePreset: .cinestillGlow
        ),

        FilmPreset(
            id: UUID(uuidString: "0A1B2C3D-4E5F-6071-8293-A4B5C6D7E8F9")!,
            name: "Desert Chrome",
            description: "Sun-baked slide color with dense blues, amber mids, and crisp contrast",
            filmFade: 0.04,
            filmContrast: 0.35,
            filmWarmth: 0.36,
            filmSaturation: 0.28,
            filmTint: 0.04,
            filmHalation: 0.12,
            filmHalationRadius: 7,
            profileIntensity: 0.95,
            splitToneShadows: 0.08,
            splitToneHighlights: 0.22,
            grainAmount: 0.08,
            grainSize: 0.75,
            colorProfile: .kodakEktar,
            tonePreset: .proviaVivid
        ),

        FilmPreset(
            id: UUID(uuidString: "1B2C3D4E-5F60-7182-93A4-B5C6D7E8F90A")!,
            name: "Rainy Tokyo Push",
            description: "Cool pavement, sodium highlights, lifted blacks, and wet-night halation",
            filmFade: 0.28,
            filmContrast: 0.16,
            filmWarmth: -0.24,
            filmSaturation: 0.08,
            filmTint: -0.18,
            filmHalation: 0.52,
            filmHalationRadius: 16,
            profileIntensity: 0.9,
            splitToneShadows: -0.30,
            splitToneHighlights: 0.24,
            grainAmount: 0.24,
            grainSize: 1.45,
            colorProfile: .cinestill800T,
            tonePreset: .cinestillGlow
        ),

        FilmPreset(
            id: UUID(uuidString: "2C3D4E5F-6071-8293-A4B5-C6D7E8F90A1B")!,
            name: "Editorial Matte",
            description: "Soft magazine contrast, lifted blacks, gentle skin warmth, restrained color",
            filmFade: 0.34,
            filmContrast: -0.18,
            filmWarmth: 0.10,
            filmSaturation: -0.10,
            filmTint: 0.06,
            filmHalation: 0.08,
            filmHalationRadius: 6,
            profileIntensity: 0.85,
            splitToneShadows: -0.06,
            splitToneHighlights: 0.12,
            grainAmount: 0.07,
            grainSize: 0.9,
            colorProfile: .kodakPortra,
            tonePreset: .portraLift
        ),

        FilmPreset(
            id: UUID(uuidString: "3D4E5F60-7182-93A4-B5C6-D7E8F90A1B2C")!,
            name: "Archive Newsprint",
            description: "Faded monochrome press scan with open shadows and chunky paper texture",
            filmFade: 0.48,
            filmContrast: -0.08,
            filmWarmth: 0.04,
            filmSaturation: -1.0,
            filmTint: -0.04,
            profileIntensity: 1.0,
            splitToneShadows: -0.08,
            splitToneHighlights: 0.06,
            grainAmount: 0.34,
            grainSize: 2.1,
            colorProfile: .blackAndWhiteTriX,
            tonePreset: .fadedVintage
        ),

        FilmPreset(
            id: UUID(uuidString: "4E5F6071-8293-A4B5-C6D7-E8F90A1B2C3D")!,
            name: "Solar Pop",
            description: "Cross-processed summer color with hot highlights and electric cyan shadows",
            filmFade: 0.08,
            filmContrast: 0.42,
            filmWarmth: 0.20,
            filmSaturation: 0.40,
            filmTint: -0.16,
            filmHalation: 0.22,
            filmHalationRadius: 9,
            profileIntensity: 1.0,
            splitToneShadows: -0.26,
            splitToneHighlights: 0.34,
            grainAmount: 0.14,
            grainSize: 1.05,
            colorProfile: .fujiVelvia,
            tonePreset: .velviaCrush
        )
    ]
}
