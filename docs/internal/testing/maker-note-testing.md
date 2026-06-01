# Maker Note Parsing Testing Guide

## Quick Start

### 1. Verify Build Success
```bash
cd ~/Documents/Photoscope
xcodebuild -scheme Photoscope -configuration Debug
# Confirm the build completes before running manual checks.
```

### 2. Test with Real RAW Files

Open Photoscope and import RAW files from Nikon or Canon cameras. The app will now:
1. Extract ISO from standard EXIF first (ISOSpeedRatings)
2. Fall back to RecommendedExposureIndex if needed
3. Fall back to maker note parsing if both above fail
4. Display the ISO source in Recovery → Advanced Controls

---

## Detailed Testing Procedures

### Test 1: ISO Source Detection

**Purpose:** Verify that ISO is correctly detected and the source is properly displayed.

**Files Needed:**
- Nikon RAW file (NEF)
- Canon RAW file (CR2/CR3)
- DNG file (if available)

**Steps:**

1. **Launch Photoscope**
   - Build and run the app from Xcode

2. **Import a Nikon RAW file**
   - File menu → Import Photos
   - Select a .NEF file from a Nikon camera

3. **Check ISO Source in Recovery Panel**
   - Click on the image to select it
   - In the Edit sidebar, find the "Recovery" section
   - Click "Advanced" to expand advanced controls
   - Observe the ISO and ISO Source fields

4. **Expected Results**
   ```
   ISO: 400
   ISO Source: EXIF Standard  (green badge)
   ```
   or
   ```
   ISO: 3200
   ISO Source: EXIF Recommended  (blue badge)
   ```
   or
   ```
   ISO: 1600
   ISO Source: Nikon MakerNote  (orange badge)
   ```

5. **Repeat with Canon CR2/CR3 file**
   - ISO Source should show "Canon MakerNote" if extracted from maker notes

**Pass Criteria:**
- ISO value displays correctly
- ISO Source badge appears with appropriate label
- Color coding matches source tier (green > blue > orange)

---

### Test 2: Maker Note Parsing Fallback Chain

**Purpose:** Verify the fallback chain works correctly when lower tiers don't have data.

**Preparation:** You'll need to find or create test files with different ISO availability:

**Scenario A: Standard ISOSpeedRatings Present**
- Most RAW files from 2010 onwards
- Expected: Source = "EXIF Standard" (green)

**Scenario B: RecommendedExposureIndex Fallback**
- Some newer cameras prefer this field
- Expected: Source = "EXIF Recommended" (blue)
- Verify: Open file with exiftool
  ```bash
  exiftool -ISO -ISOSpeedRatings -RecommendedExposureIndex photo.nef
  ```

**Scenario C: Maker Note Parsing**
- Very rare cases where only maker notes have ISO
- Expected: Source = "Nikon MakerNote" or "Canon MakerNote" (orange)

**Steps to Test Fallback:**

1. Create test file without ISOSpeedRatings (advanced - requires tool to modify EXIF)
   ```bash
   # Using exiftool to remove ISOSpeedRatings
   exiftool -ISOSpeedRatings= -RecommendedExposureIndex= photo_test.nef
   ```

2. Import the modified file
3. Verify maker note parsing triggers with expected ISO value

**Pass Criteria:**
- Fallback chain activates in correct order
- ISO value matches across all sources (verify with exiftool)

---

### Test 3: Nikon Maker Note Parsing

**Purpose:** Verify Nikon-specific maker note parsing works correctly.

**Test Files:** Nikon cameras from different generations:
- D3x00 series (D3000, D3100, D3200, D3300, etc.)
- D5x00 series (D5000, D5100, D5200, D5300, D5500, D5600)
- D7x00 series (D7000, D7100, D7200, D7500)
- Z series (Z6, Z7, Z9, etc.) — different offsets

**Test Matrix:**

| ISO Value | Source | Notes |
|-----------|--------|-------|
| 100       | ISOSpeedRatings | Standard, should work on all |
| 400       | MakerNote | Test offset detection |
| 3200      | MakerNote | Test with higher ISO |
| 12800     | MakerNote | Test with even higher ISO |
| 25600     | MakerNote | Test extended ISO range |

**Steps:**

1. Import each Nikon file
2. Check Advanced Controls for ISO and ISO Source
3. Verify the extracted ISO value matches camera settings
4. Compare with exiftool output:
   ```bash
   exiftool photo.nef | grep -i iso
   ```

**Expected Behavior:**
- D-series: Offsets 0x8A, 0x9C, 0xAA should find ISO
- Z-series: Offset 0x6E should find ISO
- If offset doesn't work, pattern scanning should find value
- Orange "MakerNote" badge indicates successful extraction

**Pass Criteria:**
- ISO values match camera settings
- Maker note extraction works for multiple camera models
- No false positives (ISO values outside 50-409600 range rejected)

---

### Test 4: Canon Maker Note Parsing

**Purpose:** Verify Canon-specific maker note parsing works correctly.

**Test Files:** Canon cameras:
- EOS R5, EOS R6 (mirrorless)
- EOS 5D Mark IV, 6D Mark II (DSLR)
- EOS M6, M50 (APS-C compact)

**Test Matrix:**

| ISO Value | Enum | Notes |
|-----------|------|-------|
| 100       | 0x14 | Standard, baseline |
| 400       | 0x1A | Common shooting ISO |
| 3200      | 0x20 | High ISO test |
| 12800     | 0x26 | Extended range |

**Steps:**

1. Import each Canon file
2. Check Advanced Controls for ISO and ISO Source
3. Verify enum-to-ISO mapping:
   - 0x14 → 100 ISO
   - 0x20 → 3200 ISO
   - etc.

4. Compare with camera's actual settings and exiftool:
   ```bash
   exiftool photo.cr2 | grep -i "iso"
   ```

**Expected Behavior:**
- Canon enum-based lookup finds ISO values
- Works across different Canon bodies (EOS R, 5D, M series)
- Orange "MakerNote" badge appears
- Enum values outside known range are rejected

**Pass Criteria:**
- ISO values match camera settings
- Enum lookups are accurate
- No false positives from random bytes

---

### Test 5: Recovery System Integration

**Purpose:** Verify ISO source information helps with recovery suggestions.

**Steps:**

1. Import a high-ISO Nikon RAW (ISO 6400+) with clipping
2. Expand Recovery → Advanced Controls
3. Verify:
   - ISO displays correctly
   - ISO Source shows the detection method used
   - Exposure analysis still works properly
   - Auto-Recovery suggestions still function
   - Noise reduction applies appropriately for the ISO level

4. Test with same ISO from different sources:
   - One file with ISOSpeedRatings
   - One file with MakerNote extraction
   - Both should show same ISO value but different sources

**Expected Behavior:**
- ISO source doesn't affect recovery suggestions (just informational)
- UI transparency helps understand data provenance
- All recovery features work regardless of ISO source

**Pass Criteria:**
- Recovery system functions normally
- ISO source information is displayed correctly
- No performance regression
- Noise reduction still scales by ISO value

---

### Test 6: Edge Cases and Error Handling

**Purpose:** Verify graceful handling of edge cases.

**Test Scenarios:**

#### 6a: Missing Maker Notes
- Import JPEG file (no maker notes)
- Expected: Falls back to ISOSpeedRatings (no "MakerNote" badge)
- Result: Should work normally, just no maker note source available

#### 6b: Corrupted Maker Notes
- Manually edit EXIF to corrupt maker notes (advanced)
- Expected: Parsing returns nil, falls back to earlier tiers
- Result: ISO still detected from ISOSpeedRatings or RecommendedExposureIndex

#### 6c: Very Old Cameras
- If available: Pre-2000 digital camera
- Expected: May not have any standard ISO fields
- Result: Show nil ISO, disable ISO-dependent features gracefully

#### 6d: Professional Cameras
- D6, D5, 1D X series
- Expected: May use different maker note formats
- Result: Offset detection should still find ISO or fall back to pattern scan

**Pass Criteria:**
- App doesn't crash on edge cases
- Fallback chain prevents data loss
- UI gracefully handles nil ISO values
- Transparent error messages (if any)

---

### Test 7: Performance Testing

**Purpose:** Verify maker note parsing doesn't impact performance.

**Test:**

1. Import 50 RAW files in batch
2. Monitor app performance:
   - Memory usage (Activity Monitor)
   - Processing time per file
   - Responsiveness of UI

3. Compare before/after:
   - Before: Only ISOSpeedRatings extraction
   - After: With maker note parsing

**Expected Results:**
- No noticeable slowdown (maker note parsing is O(n) where n is typically <10KB)
- No memory leaks
- ISO source detection doesn't block image loading
- Advanced Controls rendering is smooth

**Metrics to Check:**
```
Memory: <500MB increase for batch of 50 images
CPU: No sustained high load when parsing complete
Responsiveness: <100ms for switching between images
```

**Pass Criteria:**
- Performance is unchanged or improved
- No memory leaks
- Batch operations still fast

---

### Test 8: Visual Inspection

**Purpose:** Verify UI displays correctly with ISO source information.

**Steps:**

1. Open Recovery panel with advanced controls expanded
2. Visually inspect:
   - ISO value centered and legible
   - ISO Source badge positioned correctly
   - Badge color matches expected tier
   - Badge label is readable and accurate
   - Font sizes appropriate (11px for label, 9px for badge)

3. Test at different window sizes:
   - Narrow sidebar (collapsed)
   - Wide sidebar (expanded)
   - Full-width mode

4. Test with different ISO values:
   - Single-digit ISO (theoretical, 50)
   - Standard ISO (100-6400)
   - Extended ISO (12800, 25600)
   - Hypothetical future ISO (102400+)

**Expected Appearance:**
```
ISO:                          3200
ISO Source:  Nikon MakerNote  [orange badge]
```

**Pass Criteria:**
- All text is readable
- Badges are properly colored
- Layout is consistent across different ISO values
- No overlapping or truncation

---

## Verification Checklist

### Before Release
- [ ] Build compiles without errors
- [ ] All tests pass with no crashes
- [ ] ISO values match camera settings
- [ ] ISO source displays correctly
- [ ] Recovery system still functions normally
- [ ] Performance is acceptable
- [ ] UI renders correctly
- [ ] Edge cases are handled gracefully
- [ ] No memory leaks
- [ ] Documentation is clear

### Camera Models Tested
- [ ] Nikon D850 / D780 (or similar high-end)
- [ ] Nikon Z6 / Z7 (or similar mirrorless)
- [ ] Canon EOS R5 / R6 (or similar mirrorless)
- [ ] Canon EOS 5D Mark IV (or similar DSLR)
- [ ] DNG files (if available)

---

## Troubleshooting

### Issue: ISO shows as nil
**Solution:**
1. Verify RAW file has valid EXIF data
2. Check with exiftool: `exiftool photo.raw | grep -i iso`
3. If exiftool shows ISO but Photoscope doesn't:
   - Check if CGImageSource is extracting EXIF properly
   - Verify ISOSpeedRatings tag exists
   - Check RecommendedExposureIndex fallback

### Issue: ISO Source shows as nil
**Solution:**
1. ISO was detected from one of the four tiers but source wasn't tracked
2. Check AppState.isoSource is being set correctly
3. Verify readISOWithSource() returns tuple correctly

### Issue: Maker note ISO is incorrect
**Solution:**
1. The offset for this camera model may be different
2. Verify with exiftool: `exiftool -G1 photo.raw | grep -i iso`
3. Find correct offset and update offset arrays
4. Consider contributing offset data for future improvements

### Issue: Performance degradation
**Solution:**
1. Maker note parsing is small overhead - typically <1ms per file
2. Check if issue is elsewhere (image loading, processing)
3. Profile with Xcode Instruments if concerned
4. Compare before/after parsing only

---

## Reference Links

- **exiftool Documentation:** https://exiftool.org/
- **EXIF Standards:** https://www.exif.org/
- **Nikon Maker Note Format:** https://github.com/exiftool/exiftool/blob/master/lib/Image/ExifTool/Nikon.pm
- **Canon Maker Note Format:** https://github.com/exiftool/exiftool/blob/master/lib/Image/ExifTool/Canon.pm

---

## Future Test Scenarios

As the maker note parsing is enhanced:

1. **More Camera Support**
   - Sony alpha series
   - Fujifilm X-Trans
   - Panasonic/Lumix
   - Olympus/Pentax
   - Leaf/Phase One (medium format)

2. **More Maker Note Fields**
   - Dual ISO (Sony)
   - White balance in maker notes
   - Lens information
   - Autofocus mode
   - Flash information

3. **Performance Optimization**
   - Caching maker note results
   - Parallel processing for batch imports
   - Profile-guided optimization

4. **Advanced Features**
   - Camera model-specific offset database
   - Firmware version detection
   - Proprietary RAW format support

---

## Notes for Future Enhancement

When expanding maker note support:
1. Create a camera database with known offsets
2. Document the data source and reasoning
3. Add test files for each camera model
4. Include firmware version in tests
5. Consider contributing to exiftool project
6. Maintain compatibility with current fallback chain
