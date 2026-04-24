# Photoscope RAW ISO Processing Enhancement

## Overview

This document describes the enhanced RAW ISO processing capabilities implemented in Photoscope, focusing on native macOS framework approaches that improve RAW handling while maintaining compatibility with both RAW and JPEG workflows.

## Supported RAW Formats

Photoscope supports the following RAW formats via native macOS `CGImageSource`:

| Format | Extension | Fully Supported | Notes |
|--------|-----------|-----------------|-------|
| Canon RAW | `.cr2`, `.cr3` | ✓ | Full CGImageSource support |
| Nikon RAW | `.nef` | ✓ | Full CGImageSource support |
| Sony RAW | `.arw` | ✓ | Full CGImageSource support |
| Adobe DNG | `.dng` | ✓ | Full support including color matrices |
| Fujifilm | `.raf` | ✓ | Full CGImageSource support |
| Olympus | `.orf` | ✓ | Full CGImageSource support |
| Pentax | `.pef` | ✓ | Full CGImageSource support |
| Samsung | `.srw` | ✓ | Full CGImageSource support |
| Panasonic | `.rw2` | ⚠ | Preview via exiftool fallback |

**Note on RW2**: Panasonic RW2 files don't have full CGImageSource support on macOS. Photoscope falls back to extracting preview via `exiftool`. Full RW2 support would require external RAW libraries (libRaw, Adobe DNG SDK).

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
   - Currently placeholder implementation; full parsing requires Adobe DNG SDK
   - Enhanced via exiftool integration for complex formats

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
  - Added `extractNikonISO()` and `extractCanonISO()` placeholders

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

3. **AI-Powered Noise Reduction**
   - ML-based denoise that understands image content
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
