# Camera Profiles (DCP) Testing Guide

## Overview

This document provides comprehensive testing procedures for the Camera Profiles feature implemented in Photoscope. Camera profiles use Adobe DCP (Digital Camera Profile) files and camera-specific color matrices to enable accurate, per-camera color rendering.

Testing covers:

1. Profile matching accuracy and selection logic
2. DCP file loading and matrix extraction
3. Visual verification of color matrix effects
4. Strength multiplier behavior
5. UI integration and display
6. Edge cases and error handling
7. Performance and pipeline integration

---

## Part 1: Profile Loading & DCP File Parsing

### Test 1.1: Load Factory Profiles

**Setup:**
- Launch Photoscope with a RAW file loaded

**Expected Behavior:**
- CameraProfileManager loads factory profiles on initialization
- Profiles for common cameras (Canon EOS R5, Nikon Z9, Sony A7RIII, etc.) are available
- Profiles contain valid color matrices (9 doubles each)
- No errors during loading

**Verification Steps:**
1. Open app and load any RAW file
2. Check system logs for profile loading confirmation
3. Verify that multiple factory profiles are loaded
4. Check that profiles appear in CameraProfileManager.allProfiles

**Pass Criteria:**
- Factory profiles load without errors
- At least 12 profiles are available
- All profiles have valid cameraMake and cameraModel
- Color matrices are 9-element arrays of Doubles

---

### Test 1.2: Extract DCP File Matrices

**Setup:**
- Obtain a real DCP file (from Lightroom, Adobe DCP directory, or Neat Image)
- Use a camera with known published DCP profiles

**Expected Behavior:**
- CameraProfileManager.loadDCPFile() successfully parses TIFF metadata
- ColorMatrix1 and optional ColorMatrix2 are extracted
- Camera make/model are extracted from TIFF or EXIF data
- Profile is created with extracted matrices

**Verification Steps:**
1. Programmatically call loadDCPFile(url:) with known DCP file
2. Verify returned profile has non-nil colorMatrix1
3. Check that cameraMake and cameraModel match file contents
4. Confirm matrix values are in reasonable range (typically -1.0 to 2.0)
5. Compare extracted values against exiftool output:
   ```bash
   exiftool -s -G1 -n filename.dcp | grep -i colormatrix
   ```

**Pass Criteria:**
- DCP file parses without errors
- Extracted matrices match exiftool output
- Profile properties are correctly populated
- No crashes on malformed DCP files

---

### Test 1.3: Profile Persistence

**Setup:**
- Create a new custom camera profile
- Save it via CameraProfileManager.saveProfile()

**Expected Behavior:**
- Profile is written to ~/Library/Application Support/Photoscope/camera-profiles.json
- Profile persists after app restart
- Saved profile appears in profiles array
- JSON file is valid and readable

**Verification Steps:**
1. Create new CameraProfile with test matrices
2. Call saveProfile(_ profile:)
3. Check file exists at persistence path
4. Verify JSON structure is correct
5. Restart app
6. Confirm profile is reloaded in CameraProfileManager.profiles

**Pass Criteria:**
- Profile persists to disk
- File format is valid JSON
- Profile reloads correctly after restart
- Deletion works (removeProfile by ID)

---

## Part 2: Profile Matching

### Test 2.1: Exact Camera Match

**Setup:**
- Load RAW from Canon EOS R5 with matching factory profile

**Expected Behavior:**
- LensCorrectionManager.findMatchingProfile() returns Canon EOS R5 factory profile
- Profile auto-applies when photo is first loaded
- Blue "Applied" badge appears in Recovery > Advanced Controls
- Camera make/model displayed in badge

**Verification Steps:**
1. Load Canon EOS R5 RAW file
2. Navigate to Recovery tab > Advanced Controls
3. Verify blue badge shows "Applied"
4. Confirm badge text includes "Canon" and "EOS R5"
5. Check that colorAdjustments.cameraProfile is not nil

**Pass Criteria:**
- Profile matches correctly
- Auto-apply works on first load
- Badge appears with correct styling
- Badge text is readable and accurate

---

### Test 2.2: No Matching Profile

**Setup:**
- Load RAW from obscure or custom camera with no factory profile

**Expected Behavior:**
- findMatchingProfile() returns nil
- No camera profile section appears in UI
- No error messages or warnings
- Photo processes normally

**Verification Steps:**
1. Load RAW from unmapped camera
2. Navigate to Recovery > Advanced Controls
3. Verify no "Camera Profile" section appears
4. Confirm photo loads and processes without errors
5. Check console for no error messages

**Pass Criteria:**
- Graceful fallback when no profile found
- No visual distraction or error messaging
- Photo functionality unaffected

---

### Test 2.3: User Profile Takes Priority

**Setup:**
- Create custom user profile for "Canon EOS R5"
- Load Canon EOS R5 RAW with both user and factory profiles available

**Expected Behavior:**
- User profile matches first (before factory)
- User profile applies, not factory default
- Badge shows correct profile was selected

**Verification Steps:**
1. Create custom CameraProfile with custom colorMatrix1
2. Call saveProfile() to save as user profile
3. Load Canon EOS R5 RAW
4. Verify user profile applies (check colorMatrix values match custom)
5. Confirm badge displays user profile

**Pass Criteria:**
- User profiles correctly prioritized over factory
- Custom color matrices applied
- Correct profile identified in UI

---

## Part 3: Visual Verification of Color Effects

### Test 3.1: Color Matrix Application

**Setup:**
- Load RAW from known camera with published color matrices
- Open in Lightroom or other tool for comparison (optional but helpful)

**Expected Behavior:**
- Camera profile applies color transformation
- Overall color cast changes (typically becomes warmer or cooler)
- Color shift is smooth and natural (no color banding)
- Correction works in combination with other adjustments

**Verification Steps:**
1. Load RAW file
2. Take before screenshot (profile strength at 0%)
3. Increase profile strength to 100%
4. Take after screenshot
5. Compare color tone/saturation differences
6. Verify skin tones, grass, sky colors change appropriately
7. Apply additional adjustments (brightness, saturation) and verify they interact correctly

**Pass Criteria:**
- Color shift is visible and appropriate for camera
- No artifacts or banding
- Blending with other adjustments works smoothly
- Overall image looks more accurate (per camera color science)

---

### Test 3.2: Strength Multiplier

**Setup:**
- Load RAW with matched camera profile
- Verify profile strength slider is visible and at 100%

**Expected Behavior:**
- At 0%: No color profile effect, image looks original
- At 50%: Partial color profile effect (midway between original and full)
- At 100%: Full color profile effect (current factory matrix)
- Slider smoothly interpolates between states
- Strength percentage updates in real-time

**Verification Steps:**
1. Load RAW with auto-applied camera profile
2. Move strength slider from 0% to 100%
3. Watch image update in real-time
4. Take screenshots at 0%, 25%, 50%, 75%, 100%
5. Verify smooth progression without stepping or artifacts

**Pass Criteria:**
- Slider responds immediately
- Image updates smoothly without lag
- 0% produces original-looking image
- 100% produces fully profiled image
- Strength label updates correctly

---

### Test 3.3: Multiple Camera Profiles in One Session

**Setup:**
- Load RAW from Camera A (e.g., Canon EOS R5)
- Switch to RAW from Camera B (e.g., Nikon Z9)

**Expected Behavior:**
- Camera A profile auto-applies, shows in badge
- Switch to Camera B RAW
- Camera B profile auto-applies, shows different profile in badge
- Each photo retains its own profile assignment

**Verification Steps:**
1. Load Canon RAW → verify Canon profile in badge
2. Switch to Nikon RAW → verify Nikon profile in badge
3. Switch back to Canon → verify Canon profile still applied
4. Check that colorAdjustments.cameraProfile changes correctly

**Pass Criteria:**
- Correct profile applies for each camera
- Profiles don't bleed between photos
- Profile persistence works correctly

---

## Part 4: UI Integration Tests

### Test 4.1: Camera Profile Badge Display

**Setup:**
- Load RAW with matched camera profile

**Expected Behavior:**
- Blue "Applied" badge appears in Recovery > Advanced Controls
- Badge appears after lens correction section
- Badge shows camera make + model
- Badge styling is consistent with lens correction badge (different color)
- Badge text is readable

**Verification Steps:**
1. Navigate to Recovery > Advanced Controls
2. Look for blue badge with "Applied"
3. Check badge contains camera manufacturer and model
4. Verify position (after lens correction, before fusion analysis)
5. Check text readability and color contrast

**Pass Criteria:**
- Badge appears in correct location
- Styling is professional and consistent
- Text is legible and accurate
- Color scheme differentiates from lens correction (blue vs green)

---

### Test 4.2: Strength Slider Visibility

**Setup:**
- Load RAW with matched camera profile at default strength (100%)
- Apply custom strength value (e.g., 75%)

**Expected Behavior:**
- Slider hidden when strength is 100% (default, no need to show)
- Slider visible when strength < 99%
- Slider control is responsive
- Strength percentage displayed accurately

**Verification Steps:**
1. Load RAW with auto-applied profile
2. Verify strength slider not visible (100% default)
3. Decrease strength to 80%
4. Verify slider appears with correct value
5. Move slider and verify percentage updates

**Pass Criteria:**
- Slider visibility logic works correctly
- Values display accurately
- No unnecessary UI clutter when at default

---

### Test 4.3: Profile Information Display

**Setup:**
- Load RAW with auto-applied camera profile

**Expected Behavior:**
- Profile information accessible in Advanced Controls
- Can see applied profile details
- User can optionally disable profile via toggle (future enhancement)
- No UI crashes or layout issues

**Verification Steps:**
1. Load RAW
2. Navigate to Recovery > Advanced Controls
3. Verify camera profile section is visible and readable
4. Check that profile name/description is clear
5. Verify no layout overflow or clipping

**Pass Criteria:**
- Information displayed clearly
- Layout is stable and professional
- No visual glitches or crashes

---

## Part 5: Edge Cases & Error Handling

### Test 5.1: Missing Color Matrices

**Setup:**
- Manually create CameraProfile with nil colorMatrix1 and colorMatrix2

**Expected Behavior:**
- applyCameraProfile() gracefully handles missing matrices
- Filter is skipped, image passes through unchanged
- No crash or error

**Verification Steps:**
1. Create profile with no matrices (isValid = false)
2. Attempt to apply via ImageProcessor
3. Verify function returns unmodified image
4. Check no errors in console

**Pass Criteria:**
- Graceful handling of invalid profiles
- No crashes or exceptions
- Image processing continues normally

---

### Test 5.2: Invalid Matrix Format

**Setup:**
- Create profile with wrongly-sized matrix (e.g., 8 elements instead of 9)

**Expected Behavior:**
- applyCameraProfile() detects wrong size and skips application
- Guard statement at function start prevents CIColorMatrix call
- No crash

**Verification Steps:**
1. Create profile with invalid matrix length
2. Attempt to apply
3. Verify function returns unmodified image
4. Check guard condition works

**Pass Criteria:**
- Invalid matrices safely rejected
- No crashes or undefined behavior
- Image processing continues

---

### Test 5.3: Different Camera Manufacturers

**Setup:**
- Test with RAW files from various camera manufacturers

**Cameras to test:**
- Canon (EOS R5, 5D Mark IV)
- Nikon (Z9, D850)
- Sony (A7R V, A7S III)
- Fujifilm (X-T5)
- Panasonic (Lumix S1R)

**Expected Behavior:**
- Correct manufacturer profile applies for each camera
- No cross-manufacturer false matches
- Color rendering appropriate for each camera's color science

**Verification Steps:**
1. Load RAW from each camera
2. Verify correct profile name appears in badge
3. Check color rendering is appropriate per camera

**Pass Criteria:**
- All camera manufacturers match correctly
- No false matches between manufacturers
- Color rendering is camera-appropriate

---

### Test 5.4: EXIF-only Metadata Extraction

**Setup:**
- Use DCP file that stores camera info in EXIF instead of TIFF tags

**Expected Behavior:**
- extractMatricesFromDCP() fallback to EXIF if TIFF tags missing
- Camera make/model extracted from EXIF
- Matrices extracted from available TIFF tags

**Verification Steps:**
1. Use DCP file with EXIF-only metadata
2. Call loadDCPFile(url:)
3. Verify profile created successfully
4. Check that cameraMake and cameraModel are populated
5. Verify matrices extracted if present

**Pass Criteria:**
- Fallback to EXIF works
- Metadata extraction is flexible
- No crashes on alternative DCP structures

---

## Part 6: Pipeline Integration Tests

### Test 6.1: Pipeline Order

**Setup:**
- Load RAW with auto-applied camera profile and other adjustments

**Expected Behavior:**
- Camera profile applied at correct pipeline position (step 0c)
- Applied after lens corrections (0b)
- Applied before ISO exposure (1)
- Applied before tone curves (2)
- Interaction with other adjustments is correct

**Verification Steps:**
1. Load RAW with matched profile
2. Apply multiple adjustments (brightness, contrast, curves, etc.)
3. Verify final image looks correct with all adjustments combined
4. Compare to manual step-by-step application order
5. Verify no color banding or artifacts from processing order

**Pass Criteria:**
- Pipeline order is correct
- Profile interacts properly with other adjustments
- Final image quality is good
- No artifacts from filter chain ordering

---

### Test 6.2: Performance Impact

**Setup:**
- Load typical RAW file
- Process with camera profile enabled

**Expected Behavior:**
- CIColorMatrix filter applies efficiently
- Processing time acceptable (< 500ms for typical RAW)
- No noticeable lag when adjusting strength slider
- GPU acceleration working (Metal-backed CIContext)

**Verification Steps:**
1. Time ImageProcessor.applyToCIImage() with profile enabled
2. Time with profile disabled
3. Compare performance (should be minimal overhead)
4. Check Activity Monitor for Metal/GPU usage
5. Verify real-time preview updates smoothly

**Pass Criteria:**
- Profile application < 10ms overhead
- Real-time preview responsive
- GPU acceleration active
- No stuttering or lag

---

### Test 6.3: Interaction with Lens Corrections

**Setup:**
- Load RAW with both lens correction and camera profile auto-applied

**Expected Behavior:**
- Both profiles apply correctly in sequence
- Lens distortion corrected first, then color matrix applied
- Final image shows both corrections
- No conflicts or artifacts

**Verification Steps:**
1. Load RAW matching both lens and camera profiles
2. Verify both green and blue badges appear
3. Visually verify distortion correction + color correction both visible
4. Disable one profile, verify other still works
5. Enable both, verify combination looks natural

**Pass Criteria:**
- Both profiles apply without conflicts
- Visual corrections stack naturally
- No artifacts or color banding
- Independent toggles work correctly

---

## Part 7: Regression Tests

### Test 7.1: Backward Compatibility

**Setup:**
- Load project file from before camera profiles implementation

**Expected Behavior:**
- Old project files load without errors
- cameraProfile field is nil/default (not set)
- No unexpected color shifts on old edits
- Camera profile features disabled gracefully

**Verification Steps:**
1. Load old project with RAW files
2. Check all photos load without errors
3. Verify previous edits remain unchanged
4. Confirm no color profile applied to old edits
5. Optionally add camera profile to old edits

**Pass Criteria:**
- Old projects fully compatible
- No unwanted color changes
- Graceful degradation when profile not available
- Can upgrade old edits with new profiles

---

### Test 7.2: Existing Adjustments Unaffected

**Setup:**
- Load RAW and apply various existing color adjustments
- Disable camera profile

**Expected Behavior:**
- All existing adjustments work normally
- Camera profile doesn't interfere with other sliders
- Tone curves, saturation, vibrance, etc. all function
- Disabling profile reverts to base adjustments only

**Verification Steps:**
1. Load RAW
2. Apply brightness, contrast, saturation, curves, etc.
3. Disable camera profile (strength to 0%)
4. Verify all adjustments still visible
5. Re-enable profile, verify it blends with other adjustments

**Pass Criteria:**
- Existing adjustments unaffected
- Profile acts as compositional layer
- Independence of controls maintained

---

## Part 8: Performance & Scalability

### Test 8.1: Multiple Profiles Available

**Setup:**
- Load app with 50+ custom profiles plus factory profiles

**Expected Behavior:**
- Profile manager loads efficiently
- Profile matching is fast (< 100ms)
- UI responsiveness not affected
- Memory usage acceptable

**Verification Steps:**
1. Create 50 custom profiles (programmatically)
2. Load RAW and measure match time
3. Check memory usage before/after
4. Verify app responsiveness
5. Measure file I/O time for persistence

**Pass Criteria:**
- Match time < 100ms even with 50+ profiles
- Memory overhead < 5MB
- File load/save < 200ms
- UI stays responsive

---

## Test Data & Resources

### Recommended Test Images

1. **Manufactured Color Targets** - Macbeth ColorChecker for accurate color comparison
2. **Skin Tones** - Portrait photos to verify skin tone rendering
3. **Landscapes** - Testing sky, grass, water colors
4. **White Balance Variations** - Tungsten, daylight, mixed lighting
5. **High Contrast** - To verify color separation and no banding

### DCP File Sources

- Adobe Lightroom (installed profiles): `/Library/Application Support/Adobe/CameraRaw/CameraProfiles/`
- Neat Image: `~/Documents/Neat Image/` (includes camera-specific DCPs)
- Self-created via calibration tools (Datacolor SpyderChecker, X-Rite ColorChecker)

---

## Documentation & Reporting

### What to Document When Testing

- Camera model and firmware tested
- DCP source (factory, custom, location)
- Observed color shifts (before/after descriptions)
- Performance measurements
- Any unexpected behavior
- Visual artifacts observed

### Test Report Template

```
Test Date: [YYYY-MM-DD]
Tester: [Name]
Photoscope Version: [Version]

Test Case: [Test number and name]
Camera: [Camera model]
DCP Source: [File path or description]
Profile: [Camera profile used]

Expected Result: [Description]
Actual Result: [Description]
Status: [PASS/FAIL]
Notes: [Any observations, screenshots, measurements]
```

---

## Known Limitations & Future Improvements

### Current Limitations

1. **Matrix Blending Simplistic**: Strength multiplier applies to diagonal only. Could improve by blending full matrix toward identity matrix.

2. **Single Illuminant**: Currently uses only ColorMatrix1 (D65). Could implement automatic illuminant selection based on white balance.

3. **No Tone Curve from DCP**: Some DCPs include tone curves; currently using only color matrices.

4. **No Forward Matrix**: ForwardMatrix tags are extracted but not applied. Could implement for more accurate XYZ→RGB transformation.

5. **No Profile Editor UI**: Users can import DCP files but cannot visually edit profiles or create from scratch.

### Future Enhancements

1. **Illuminant-aware Application**: Automatically select ColorMatrix1/2 based on white balance temperature
2. **Tone Curve Application**: Parse and apply DCP tone curves
3. **Profile Editor**: Visual interface to create/modify color matrices
4. **Per-Camera Presets**: Different profiles for same camera at different ISO ranges
5. **DCP Library Manager**: Browser/organizer for DCP files
6. **Comparison Mode**: Before/after view of profile effects
7. **Profile Training**: Generate custom profiles from known color targets

---

## Conclusion

Camera Profiles provide professional color accuracy by applying camera-specific color matrices. Testing should focus on:

1. **Accuracy**: Profiles match the correct cameras and apply correct matrices
2. **Visual Quality**: Color rendering is accurate and natural
3. **Usability**: Auto-apply works, UI is intuitive, controls responsive
4. **Robustness**: Edge cases handled gracefully, no crashes
5. **Performance**: Processing efficient, real-time preview smooth

All tests in this guide should pass for the feature to be considered production-ready.
