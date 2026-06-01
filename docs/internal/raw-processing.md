# RAW Processing Notes

## Overview

This document describes Photoscope's current RAW and ISO metadata paths. The app primarily relies on native macOS frameworks and uses optional `exiftool` integration only where the build and sandbox configuration allow it.

## RAW Format Handling

RAW compatibility depends on the macOS ImageIO/Core Image stack available on the user's system. The table below reflects the intended handling path rather than a guarantee for every camera model.

| Format | Extension | Primary Path | Notes |
|--------|-----------|--------------|-------|
| Canon RAW | `.cr2`, `.cr3` | ImageIO/Core Image | Depends on macOS camera support |
| Nikon RAW | `.nef` | ImageIO/Core Image | Depends on macOS camera support |
| Sony RAW | `.arw` | ImageIO/Core Image | Depends on macOS camera support |
| Adobe DNG | `.dng` | ImageIO/Core Image | Includes DNG metadata when exposed by the system |
| Fujifilm | `.raf` | ImageIO/Core Image | Depends on macOS camera support |
| Olympus | `.orf` | ImageIO/Core Image | Depends on macOS camera support |
| Pentax | `.pef` | ImageIO/Core Image | Depends on macOS camera support |
| Samsung | `.srw` | ImageIO/Core Image | Depends on macOS camera support |
| Panasonic | `.rw2` | ImageIO/Core Image, optional preview fallback | Some variants may need a bundled `exiftool` helper for embedded previews |

**Note on RW2**: Some Panasonic RW2 files have limited ImageIO support on macOS. Photoscope can use an `exiftool` preview fallback in builds that provide an allowed executable helper. Full independent RW2 decoding would require an external RAW library such as LibRaw or Adobe DNG SDK.

## ISO Detection Enhancement

### Extended Fallback Chain

Photoscope now uses a robust fallback chain for ISO detection, checking multiple EXIF sources:

1. **ISOSpeedRatings** (EXIF 2.2, most common)
   - Primary source for most cameras
   - Stored as array or single integer
   - Example: ISO 6400

2. **RecommendedExposureIndex** (EXIF 2.3+)
   - Fallback when ISOSpeedRatings unavailable
   - Some manufacturers (e.g., certain Leica models) prefer this field
   - More explicit exposure intent from camera

3. **Maker Notes** (Camera-specific)
   - Nikon: Sensitivity field in maker notes
   - Canon: ISO Speed field in maker notes
   - Sony: ISO Info in maker notes
   - Native maker-note parsing is intentionally limited because camera-specific formats vary widely
   - Optional `exiftool` integration can provide richer metadata in builds that include an allowed helper

### Usage

```swift
// Get ISO with source information
if let (iso, source) = photo.readISOWithSource() {
    print("ISO: \(iso), Source: \(source)")
    // source could be: "ISOSpeedRatings", "RecommendedExposureIndex", "MakerNote:Nikon", etc.
}

// Backward compatible: just get ISO value
if let iso = photo.readISO() {
    print("ISO: \(iso)")
}
```

### ISO Source Tracking in UI

The `AppState` now tracks:

```swift
@Published var nativeISO: Int? = nil      // The ISO value from EXIF
@Published var isoSource: String? = nil   // Where it came from: "ISOSpeedRatings", etc.
```

This transparency helps users understand which EXIF field was used and aids debugging exposure issues.

## RAW Metadata Extraction

### DNG-Specific Tags

For DNG and RAW files, Photoscope extracts color-science metadata:

```swift
struct RAWMetadata {
    var whiteLevel: Int?           // Raw sensor max value (typically 4095, 16384, or 65535)
    var blackLevel: Int?           // Raw sensor black point
    var colorMatrix1: [Double]?    // Camera → XYZ matrix (D65 illuminant)
    var colorMatrix2: [Double]?    // Camera → XYZ matrix (tungsten illuminant)
    var cameraModel: String?       // DNG-embedded camera model
    var uniqueID: String?          // Unique sensor identifier
}
```

### Usage

```swift
let photo = PhotoItem(url: rawFileURL)
let exif = photo.loadFullEXIF()

if let raw = exif.rawMetadata {
    if let whiteLevel = raw.whiteLevel {
        print("Sensor white level: \(whiteLevel)")
    }
    if let colorMatrix1 = raw.colorMatrix1 {
        print("Camera color matrix (D65): \(colorMatrix1)")
        // Could be used for advanced white balance or color science
    }
}
```

### Future Use

Extracted RAW metadata enables:

- **Advanced Color Science**: Apply camera-specific color matrices for more accurate color rendering
- **Highlight Recovery**: Use white level for intelligent clipping recovery
- **Camera-Specific Presets**: Different noise reduction per camera model
- **White Balance Accuracy**: Camera-specific WB multipliers

## ISO-Aware Noise Reduction

### Rationale

High ISO photographs have visibly more sensor noise. Photoscope automatically adjusts noise reduction strength based on detected ISO:

- **Low ISO (100-400)**: 1.0× multiplier — minimal denoise, preserve detail
- **Mid ISO (800-1600)**: 1.2× multiplier — gentle denoise
- **Mid-High ISO (3200)**: 1.5× multiplier — balanced
- **High ISO (6400)**: 2.0× multiplier — more aggressive
- **Very High ISO (12800+)**: 2.5-4.0× multiplier — strong denoise

### How It Works

```swift
// In ImageProcessor.applyToCIImage()
let baseNoiseLevel = Float(adj.noiseReduction * 0.05)
let isoMultiplier = calculateISONoiseMultiplier(adj.iso, nativeISO: nativeISO)
let finalNoiseLevel = baseNoiseLevel * isoMultiplier

// Apply CINoiseReduction with ISO-aware strength
```

### User Control

The manual `noiseReduction` slider (0.0–1.0) remains independent:

- A setting of 0 = no noise reduction, regardless of ISO
- A setting of 0.5 = baseline denoise (ISO-adjusted automatically)
- A setting of 1.0 = maximum denoise (ISO-adjusted automatically)

### Example Workflow

1. Load high-ISO photo (e.g., ISO 6400)
2. Set `noiseReduction = 0.5` (baseline)
3. Photoscope applies 2.0× multiplier automatically
4. Result: Effective noise reduction equivalent to 1.0 on low ISO photos
5. User can override by adjusting the slider directly

## Color Space Processing

### Current Approach

- **JPEG files**: Processed in sRGB working space (current behavior)
- **RAW files**: Processed in sRGB working space

### Future Enhancement (Phase 3)

To enable linear color space processing for RAW:

1. Detect if source is RAW (checked via PhotoItem.isRAW)
2. Create a separate CIContext with `extendedLinearSRGB` working space
3. Apply ISO adjustments in linear space (more physically accurate)
4. Tone map back to sRGB for display

Benefits:

- **More accurate**: ISO is a linear sensor gain; linear space preserves this accuracy
- **Better shadows**: Shadow lifting behaves more naturally
- **Tone curve fidelity**: S-curves look correct in linear space
- **No performance cost**: GPU still does processing, just different color space

### Implementation Notes

This would require architectural changes to CIContext handling since the current implementation uses a static shared context. Recommended approach:

```swift
// Create dynamic context based on source format
static func createContextForRAW(_ isRAW: Bool) -> CIContext {
    let colorSpace = isRAW ?
        CGColorSpace(name: CGColorSpace.extendedLinearSRGB) :
        CGColorSpace(name: CGColorSpace.sRGB)

    return CIContext(options: [
        .useSoftwareRenderer: false,
        .workingColorSpace: colorSpace as Any
    ])
}
```

## Processing Pipeline

The image processing pipeline applies adjustments in this order:

```
1. Transform (flip, rotate, crop)
2. ISO Exposure Adjustment (EV calculation from ISO ratio)
   ↓ ISO-aware noise reduction multiplier applied
3. Color Controls (brightness, contrast, saturation)
4. Tone Curve
5. White Balance + Tint
6. Vibrance
7. Vignette
8. Noise Reduction (with ISO-aware multiplier)
9. Curves (RGBW)
10. Hue vs Hue
11. FX (Film Emulation, Bloom, Grain)
```

## Implementation Details

### Files Modified

- **PhotoItem.swift**
  - Added `readISOWithSource()` method with fallback chain
  - Added `loadRAWMetadata()` method for DNG tag extraction
  - Added limited Nikon and Canon maker-note ISO extraction helpers

- **RAWMetadata.swift** (new)
  - Defines RAW-specific metadata structure
  - Stores DNG color matrices and sensor info

- **EXIFMetadata.swift**
  - Added `rawMetadata: RAWMetadata` field
  - Stores RAW metadata alongside camera info

- **ImageProcessor.swift**
  - Modified noise reduction to use `calculateISONoiseMultiplier()`
  - Added ISO-aware noise level calculation
  - Fixed bug: changed `context.createCGImage()` to `ciContext.createCGImage()`

- **AppState.swift**
  - Added `@Published var isoSource: String?` for ISO source tracking
  - Updated image loading to capture ISO source

### Testing Checklist

- [ ] Load RAW file with ISOSpeedRatings → confirm ISO reads correctly
- [ ] Load RAW file with RecommendedExposureIndex → confirm fallback works
- [ ] Load DNG file → confirm color matrices extract (if available)
- [ ] Low ISO (100): Verify noise reduction is minimal
- [ ] High ISO (6400+): Verify noise reduction is more aggressive
- [ ] Manual slider: Confirm it still overrides all automatic adjustments
- [ ] Before/After toggle: Confirm transform-inclusive comparison shows correctly
- [ ] JPEG files: Confirm they still process normally (no changes to behavior)

## Future Enhancements

1. **Full DNG SDK Integration**
   - Custom demosaicing for RAW data
   - Access to Bayer pattern information
   - Camera-specific calibration profiles

2. **Camera-Specific Presets**
   - Different noise profiles per camera model
   - Manufacturer-specific white balance multipliers
   - Dual ISO support (Sony, some mirrorless)

3. **ML-Assisted Noise Reduction**
   - Model-assisted denoise that accounts for image content
   - Preserve important details while reducing noise
   - Trained on specific camera models

4. **Exposure Fusion**
   - Compare with JPEG sidecar for exposure reference
   - Automatic exposure correction suggestions

5. **Advanced Color Science**
   - Apply extracted color matrices for rendering
   - XYZ → Lab workflow for perceptual accuracy

## References

- **EXIF 2.3 Specification**: ISO Speed Rating fields
- **Adobe DNG Specification**: DNG color science and metadata
- **macOS Core Image**: CIContext, CIFilter documentation
- **CGImageSource**: RAW format support documentation

## Support & Debugging

### ISO Detection Issues

If ISO doesn't read correctly:

1. Check `isoSource` property in AppState
2. If `nil`, EXIF data may be missing or malformed
3. Try exiftool to verify EXIF data: `exiftool -ISO filename.raw`
4. Check for maker note obfuscation (some manufacturers encrypt maker notes)

### RAW Metadata Extraction

If DNG tags don't extract:

1. Verify file is valid DNG (try opening in other editors)
2. Check file permissions
3. Use exiftool to verify tags: `exiftool -WhiteLevel -BlackLevel filename.dng`

### Noise Reduction Behavior

If noise reduction doesn't seem ISO-aware:

1. Confirm `noiseReduction` slider is > 0
2. Check console for any processing errors
3. Try with different ISO values
4. Verify photo has valid ISO in EXIF
