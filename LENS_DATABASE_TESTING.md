# Lens Database Integration Testing Guide

## Overview

This guide provides comprehensive testing procedures for the Lens Database Integration feature in Photoscope. The feature extracts lens EXIF metadata and displays it in the Recovery panel's Advanced Controls section.

---

## Quick Start

### 1. Verify Build Success
```bash
cd ~/Documents/Photoscope
xcodebuild -scheme Photoscope -configuration Debug
# Should show: BUILD SUCCEEDED
```

### 2. Import RAW Files and Check Lens Display

Open Photoscope and import RAW files from various cameras. The app will now:
1. Extract lens data from standard EXIF fields (LensModel, LensMake, FocalLength, MaxAperture)
2. Parse focal length ranges and aperture values
3. Display lens information in Recovery → Advanced Controls section
4. Normalize lens names for professional appearance

---

## Detailed Testing Procedures

### Test 1: Lens Data Extraction Verification

**Purpose:** Verify that lens information is correctly extracted from EXIF.

**Files Needed:**
- Canon RAW file (CR2/CR3) with EF or RF mount lens
- Nikon RAW file (NEF) with AF-S or Z mount lens
- Sony RAW file (ARW) with FE mount lens
- DNG file (if available)

**Steps:**

1. **Launch Photoscope**
   - Build and run the app from Xcode

2. **Import a Canon RAW file with known lens**
   - File menu → Import Photos
   - Select a CR2 or CR3 file
   - Note the lens used when taking the photo

3. **Check Lens Display in Recovery Panel**
   - Click on the image to select it
   - In the Edit sidebar, find the "Recovery" section
   - Click "Advanced" to expand advanced controls
   - Observe the lens information fields

4. **Expected Results**
   ```
   Lens Model:      [Canon EF 24-70mm ƒ/2.8L USM]
   Settings:        [35 mm @ ƒ/2.8]
   Focal Range:     [24–70 mm]
   Aperture Range:  [ƒ/2.8–ƒ/32]
   ```

5. **Verify Against exiftool**
   ```bash
   # Check EXIF lens data
   exiftool photo.cr2 | grep -i "lens"

   # Compare with Photoscope display:
   # - Lens Model should match (possibly with normalized formatting)
   # - Focal length shown should be actual shooting focal length
   # - Aperture shown should be shooting aperture (ƒ/2.8, etc.)
   ```

6. **Repeat with Nikon and Sony files**
   - Canon EF/RF lenses display correctly
   - Nikon AF-S/AF-P/Z lenses display correctly
   - Sony FE mount lenses display correctly

**Pass Criteria:**
- Lens data displays in Advanced Controls
- Formatting is professional (ƒ/ symbol, proper spacing)
- Lens names match camera EXIF data
- Focal length and aperture match shooting settings

---

### Test 2: Lens Extraction Edge Cases

**Purpose:** Verify graceful handling of edge cases in lens data.

**Test Scenarios:**

#### 2a: Missing Lens Information
- Import JPEG file (no lens EXIF in some JPEGs)
- Expected: "Lens Model:" field doesn't appear
- Result: UI gracefully handles missing lens data

#### 2b: Prime Lenses (no focal range)
- Import RAW shot with prime lens (50mm, 35mm, 85mm, etc.)
- Expected:
  ```
  Lens Model:     [EF 50mm ƒ/1.8]
  Settings:       [50 mm @ ƒ/1.8]
  ```
  (Focal Range and Aperture Range not shown for primes)

#### 2c: Zoom Lenses with Full Range Data
- Import RAW shot with zoom lens (24-70, 18-135, 24-105, etc.)
- Expected:
  ```
  Lens Model:     [RF 24-105mm F4L IS USM]
  Settings:       [50 mm @ ƒ/5.6]  (actual shooting values)
  Focal Range:    [24–105 mm]       (lens capability)
  Aperture Range: [ƒ/4.0–ƒ/32]     (lens aperture range)
  ```

#### 2d: Vintage or Unknown Lenses
- Import RAW with third-party lens (Sigma, Tamron, Zeiss, etc.)
- Expected: Still extracts and displays lens model
- Verify: Name formatting is correct regardless of manufacturer

#### 2e: Very Long Lens Names
- Import RAW with long lens name (e.g., "Sigma 100-400mm f/5-6.3 DG OS HSM Contemporary")
- Expected: Text truncates cleanly or wraps appropriately
- Verify: UI layout remains stable with long lens names

**Pass Criteria:**
- All edge cases handled gracefully (no crashes)
- Missing data doesn't show empty fields
- Prime vs. zoom distinction is clear
- Long lens names display properly

---

### Test 3: Lens Normalization

**Purpose:** Verify that lens names are normalized consistently.

**Test Cases:**

| Raw EXIF | Expected Normalized | Purpose |
|----------|-------------------|---------|
| "Canon EF 24-70mm f/2.8L USM" | "EF 24-70mm ƒ/2.8L USM" | Remove "Canon" prefix, f/ → ƒ/ |
| "AF-S Nikkor 50mm f/1.8G" | "AF-S Nikkor 50mm ƒ/1.8G" | Keep AF-S designation, f/ → ƒ/ |
| "FE 24-105mm F4 G OSS" | "FE 24-105mm ƒ/4 G OSS" | Standardize F/ → ƒ/ |
| "Sigma 35mm f/1.4 DG HSM Art" | "Sigma 35mm ƒ/1.4 DG HSM Art" | Third-party lens, normalize formatting |

**Steps:**

1. Create test cases with different EXIF lens values
2. Import into Photoscope
3. Verify displayed lens name matches expected normalized format
4. Check that all formatting is consistent (ƒ/ symbol, spacing)

**Pass Criteria:**
- Redundant prefixes removed appropriately
- f/ consistently changed to ƒ/
- Extra whitespace cleaned up
- Professional appearance

---

### Test 4: Focal Length and Aperture Extraction

**Purpose:** Verify accurate parsing of focal length and aperture from lens model strings.

**Test Cases:**

**Focal Length Patterns:**
| Pattern | Example | Expected |
|---------|---------|----------|
| Range with dash | "24-70mm" | min: 24, max: 70 |
| Range with en-dash | "24–70mm" | min: 24, max: 70 |
| Prime lens | "50mm" | min: 50, max: 50 |
| No unit | "24-70" | min: 24, max: 70 |
| Float values | "24.5-70.2mm" | min: 24.5, max: 70.2 |

**Aperture Patterns:**
| Pattern | Example | Expected |
|---------|---------|----------|
| f/ prefix | "f/2.8" | 2.8 |
| ƒ/ prefix | "ƒ/1.4" | 1.4 |
| F/ uppercase | "F/4.0" | 4.0 |
| Range notation | "ƒ/2.8-ƒ/32" | 2.8 (max) |

**Steps:**

1. Test normalization with various lens string formats
2. Verify focal ranges are extracted correctly
3. Verify aperture values are extracted correctly
4. Test edge cases (non-standard formats, missing values)

**Pass Criteria:**
- Focal length ranges parsed correctly
- Aperture values extracted accurately
- Non-standard formats handled gracefully
- No false positives (random numbers not parsed as focal/aperture)

---

### Test 5: Integration with Recovery System

**Purpose:** Verify lens data doesn't interfere with recovery system operation.

**Steps:**

1. Import a high-ISO RAW with known lens
2. Expand Recovery panel
3. Verify:
   - Lens information displays correctly
   - Exposure analysis still works normally
   - Recovery suggestions still function
   - Clipping detection still works
   - All other Recovery features operational

4. Test lens display with different screen sizes
   - Narrow sidebar (lens info should still be readable)
   - Wide sidebar (layout should look balanced)
   - Mobile-like window (text should wrap appropriately)

**Expected Behavior:**
- Lens display doesn't affect recovery functionality
- UI is responsive to window size changes
- No performance degradation
- All recovery features work independently of lens data

**Pass Criteria:**
- Recovery system fully functional
- Lens data displayed without conflicts
- No UI layout issues
- Performance unchanged

---

### Test 6: Lens Information Availability

**Purpose:** Verify lens data display based on image type and lens availability.

**Test Matrix:**

| Image Type | Expected | Behavior |
|-----------|----------|----------|
| RAW with lens EXIF | Display full lens info | Shows Model, Focal, Aperture, Range |
| RAW without lens | No lens section | Advanced Controls shows only ISO/Camera |
| JPEG with lens | Display lens info | Extracts from JPEG EXIF |
| JPEG without lens | No lens section | Graceful fallback |
| DNG with lens matrix | Display lens info | Including ColorMatrix if available |
| Old RAW (pre-2000) | May lack lens data | Shows only available data |

**Steps:**

1. Import different image types
2. Check which fields appear based on available data
3. Verify graceful handling of missing fields
4. Test with older camera files
5. Test with professional camera files

**Pass Criteria:**
- Appropriate fields display based on available data
- No empty or "Unknown" fields shown when data unavailable
- Consistent behavior across camera models
- Professional appearance regardless of data availability

---

### Test 7: Camera-Specific Testing

**Purpose:** Verify lens extraction works across different camera manufacturers.

**Test with Multiple Cameras:**

#### Canon (EF Mount)
- EOS 5D Mark IV, 6D Mark II
- Expected: Lens data includes EF designation
- Verify: Focal length and aperture ranges correct

#### Canon (RF Mount)
- EOS R5, R6, R7
- Expected: Lens data shows RF mount lenses
- Verify: Modern RF lens data extracted correctly

#### Nikon (AF-S Mount)
- D850, D780, D5
- Expected: AF-S designation, lens names recognized
- Verify: Focal ranges and apertures correct

#### Nikon (Z Mount)
- Z9, Z7, Z6 II
- Expected: Z mount lenses identified
- Verify: Modern Z mount lens data extracted

#### Sony (FE Mount)
- A7 IV, A7R V
- Expected: FE lens designation
- Verify: Focal lengths and apertures parsed

**For Each Camera:**
1. Import sample RAW files
2. Check lens display against known specs
3. Compare with exiftool output
4. Verify consistency across multiple lenses

**Pass Criteria:**
- Lens data accurate for each camera type
- Manufacturer-specific naming conventions respected
- Focal length and aperture values correct
- Professional lens names displayed

---

### Test 8: UI Appearance and Layout

**Purpose:** Verify visual presentation of lens information.

**Test:**

1. **Typography**
   - Lens model: 11px medium weight (same as labels)
   - Values: 10px semibold monospaced (same as ISO/metadata)
   - Color: .secondary (gray, consistent with other metadata)
   - Symbol: ƒ/ properly rendered (not broken)

2. **Spacing**
   - Divider appears before lens section (if any lens data)
   - Consistent padding with other sections
   - No overlapping text
   - Proper alignment (labels left, values right)

3. **Responsive Design**
   - Text wraps appropriately for long lens names
   - Layout stable at different window sizes
   - No text clipping or truncation issues
   - Icons/symbols render correctly

4. **Consistency**
   - Formatting matches other metadata fields
   - Color scheme matches Recovery section
   - Font sizes match surrounding UI
   - Spacing follows established patterns

**Expected Appearance:**
```
──────────────────────────────────
Lens Model:      [Canon EF 24-70mm ƒ/2.8L USM]
Settings:        [35 mm @ ƒ/2.8]
Focal Range:     [24–70 mm]
Aperture Range:  [ƒ/2.8–ƒ/32]
──────────────────────────────────
```

**Pass Criteria:**
- Typography is professional and readable
- Layout is stable and responsive
- Colors match existing design
- No rendering issues with special characters
- Consistent with app's design language

---

### Test 9: Performance Testing

**Purpose:** Verify lens extraction doesn't impact performance.

**Test:**

1. **Startup Performance**
   - Import 50 RAW files with various lenses
   - Monitor startup time (should be unchanged)
   - Check memory usage (should be minimal)

2. **Photo Switching**
   - Rapidly switch between photos in batch
   - Verify lens info updates quickly
   - No lag or stutter in UI
   - <100ms response time

3. **Batch Operations**
   - Load large library
   - Verify all lens data extracted
   - No noticeable slowdown
   - Memory remains stable

4. **Advanced Controls Panel**
   - Open/close Advanced Controls
   - Monitor performance (should be instant)
   - No jank or animation delays
   - Scrolling smooth if content overflows

**Metrics to Check:**
- Startup time: <1 second additional
- Memory per photo: <1 KB for lens data
- CPU during extraction: <10% spike
- Frame rate: consistent 60 FPS in UI

**Pass Criteria:**
- No measurable performance regression
- Lens extraction doesn't block UI
- Memory usage minimal
- Smooth user experience

---

## Verification Checklist

### Before Release
- [ ] Build compiles without errors
- [ ] All tests pass with no crashes
- [ ] Lens data extracted correctly from samples
- [ ] UI displays lens information properly
- [ ] Lens display works with recovery system
- [ ] Edge cases handled gracefully
- [ ] Performance is acceptable
- [ ] All camera types tested
- [ ] Visual presentation is professional
- [ ] Documentation is clear

### Camera Models Tested
- [ ] Canon EOS R5 (RF mount)
- [ ] Canon EOS 5D Mark IV (EF mount)
- [ ] Nikon Z9 (Z mount)
- [ ] Nikon D850 (AF-S mount)
- [ ] Sony A7 IV (FE mount)
- [ ] (Additional: Fujifilm, Panasonic, DNG files)

### Lens Types Tested
- [ ] Prime lenses (50mm, 35mm, 85mm)
- [ ] Standard zoom (24-70mm range)
- [ ] Wide zoom (16-35mm range)
- [ ] Telephoto zoom (70-200mm range)
- [ ] Third-party (Sigma, Tamron, Zeiss)
- [ ] Older/vintage lenses

---

## Known Limitations & Workarounds

### Issue: EXIF LensInfo array not available for all lenses

**Solution:** Fallback displays just lens model and shooting settings, omits focal/aperture range. Still provides useful information.

### Issue: Some cameras don't store LensMake in EXIF

**Solution:** Display lens model only. LensNormalizer can infer manufacturer from model string in future enhancements.

### Issue: Zoom lenses show wide aperture range (e.g., ƒ/2.8–ƒ/32)

**Solution:** This is accurate — zoom lenses have variable aperture. Display shows widest and smallest f-numbers the lens can achieve.

### Issue: Third-party lenses show generic names

**Solution:** EXIF data is limited. Recommend users manually edit in MetadataEditorView if more detail needed.

---

## Future Enhancement Opportunities

### Phase 2: Lens Profile Integration
- Store lens correction profiles per model
- Apply vignetting correction
- Apply distortion correction
- Per-lens white balance adjustment

### Phase 3: Lens Database UI
- Filter photos by lens used
- Show which lenses are in library
- Lens usage statistics
- Sort/organize by lens

### Phase 4: Advanced Lens Matching
- Match against comprehensive lens database
- Suggest corrections based on lens
- Link to lens reviews and specs
- Integration with external lens databases

---

## References

- **exiftool EXIF Tags:** https://exiftool.org/tags/EXIF.html
- **Canon EXIF:** https://github.com/exiftool/exiftool/blob/master/lib/Image/ExifTool/Canon.pm
- **Nikon EXIF:** https://github.com/exiftool/exiftool/blob/master/lib/Image/ExifTool/Nikon.pm
- **Sony EXIF:** https://github.com/exiftool/exiftool/blob/master/lib/Image/ExifTool/Sony.pm

---

## Test Data Management

### Recommended Test Photo Library

Maintain a small test library with known lenses for regression testing:

```
TestPhotos/
├── Canon/
│   ├── EOS5D_EF24-70mm_f2.8.CR2
│   ├── EOSR5_RF24-105mm_f4.CR3
│   └── EOSR_RF50mm_f1.8.CR3
├── Nikon/
│   ├── D850_AF-S24-70mm.NEF
│   ├── Z9_Z24-70mm.NEF
│   └── D850_AF-S50mm.NEF
├── Sony/
│   ├── A7IV_FE24-105mm.ARW
│   └── A7RV_FE70-200mm.ARW
└── ThirdParty/
    ├── Sigma_35mm_f1.4.NEF
    └── Tamron_28-75mm.NEF
```

Each test photo should have known lens specifications documented for reference.

---

## Conclusion

This testing guide provides comprehensive coverage of the Lens Database Integration feature. By following these procedures, you can ensure the feature works reliably across different cameras, lenses, and use cases while maintaining app performance and visual consistency.

Happy testing! 🎯
