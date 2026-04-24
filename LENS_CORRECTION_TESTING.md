# Lens Correction Profile Testing Guide

## Overview

This document provides comprehensive testing procedures for the Lens Correction Profiles system implemented in Photoscope. Testing covers:

1. Profile matching accuracy and matching logic
2. Visual verification of optical corrections (distortion, vignetting, CA)
3. Strength multiplier behavior
4. UI integration and display
5. Edge cases and error handling
6. Performance and pipeline integration

---

## Part 1: Profile Matching Tests

### Test 1.1: Exact Camera/Lens Match

**Setup:**
- Use a RAW file from Canon EOS 5D Mark IV with Canon EF 24-70mm f/2.8L USM lens at 35mm focal length

**Expected Behavior:**
- LensCorrectionManager.findMatchingProfile() returns "Canon EF 24-70mm f/2.8L" factory profile
- Profile applies automatically when photo is first loaded
- Green "Applied" badge appears in Recovery > Advanced Controls

**Verification Steps:**
1. Load the RAW file in Photoscope
2. Navigate to Recovery > Advanced Controls
3. Scroll down to lens correction section
4. Verify badge shows "Applied" with active correction summary
5. Check that correction type matches factory profile (should show distortion %, vignette %)

**Pass Criteria:**
- Badge appears within 1 second of photo load
- Correction summary matches factory profile parameters
- No error messages in console

---

### Test 1.2: Partial Lens Model Match

**Setup:**
- Use a RAW file with a third-party lens that has partial match (e.g., "Sigma 35mm f/1.4" matching to factory "Sigma 35mm f/1.4 DG HSM Art")

**Expected Behavior:**
- LensCorrectionManager.findMatchingProfile() returns matching factory profile even with minor name variations
- Auto-apply occurs correctly
- Applied corrections should be reasonable for the actual lens

**Verification Steps:**
1. Load RAW with Sigma 35mm lens
2. Verify badge appears in Recovery > Advanced Controls
3. Check correction summary shows Sigma-specific corrections
4. Visually inspect applied distortion (35mm primes typically have minimal distortion)

**Pass Criteria:**
- Match succeeds despite minor name variations
- Applied corrections are appropriate for lens type
- No false matches to other lens manufacturers

---

### Test 1.3: No Matching Profile

**Setup:**
- Use a RAW file with an obscure or custom lens that has no factory profile

**Expected Behavior:**
- LensCorrectionManager.findMatchingProfile() returns nil
- No lens correction badge appears
- User can manually apply custom profile or leave disabled
- No error messages or warnings

**Verification Steps:**
1. Load RAW with unmapped lens
2. Navigate to Recovery > Advanced Controls
3. Verify no lens correction section appears
4. Check that photo loads without errors

**Pass Criteria:**
- Graceful fallback when no profile found
- No visual distraction or error messaging
- Photo processes normally with no corrections

---

### Test 1.4: Zoom Lens at Different Focal Lengths

**Setup:**
- Use RAW files from same lens at different focal lengths (e.g., Canon EF 24-70mm at 24mm, 35mm, 70mm)

**Expected Behavior:**
- All match the same factory profile
- Profile uses mid-point focal length (typically 45mm) which applies reasonable corrections across range
- Corrections should look natural at different focal lengths

**Verification Steps:**
1. Load three RAW files from same zoom lens at different focal lengths
2. For each file, verify that same factory profile applies
3. Compare visual appearance across focal lengths
4. Verify no severe distortion artifacts at extremes

**Pass Criteria:**
- All three files match to same factory profile
- Corrections look reasonable at all focal lengths
- No visible overcorrection or artifacts

---

## Part 2: Visual Verification of Corrections

### Test 2.1: Distortion Correction - Barrel Correction

**Setup:**
- Use a RAW file with known barrel distortion (wide-angle lens, e.g., 16-35mm at 16mm)
- Load test image with straight lines (architectural photo or grid pattern)

**Expected Behavior:**
- Before correction: straight lines bow outward, especially at edges
- After correction: straight lines appear straight
- Correction is subtle, not over-corrected

**Verification Steps:**
1. Load architectural RAW with wide-angle lens
2. Note position of lens correction strength slider (should be 100% by default)
3. Look for straight vertical/horizontal lines (building edges, windows, etc.)
4. Visually verify that bowed lines are straightened
5. Toggle correction on/off to see before/after

**Pass Criteria:**
- Barrel distortion noticeably reduced
- No over-correction (lines should not curve opposite direction)
- Correction is proportional to lens profile parameters
- Image quality maintained (no artifacts at edges)

---

### Test 2.2: Distortion Correction - Pincushion Correction

**Setup:**
- Use a RAW file with pincushion distortion (telephoto lens, e.g., 70-200mm)
- Load test image with straight lines

**Expected Behavior:**
- Before correction: straight lines bow inward, especially at edges
- After correction: straight lines appear straight
- Correction is appropriate for telephoto lens

**Verification Steps:**
1. Load telephoto RAW with grid or architectural subject
2. Look for lines that curve inward at image edges
3. Verify correction straightens these lines
4. Compare to barrel correction test (opposite effect)

**Pass Criteria:**
- Pincushion distortion noticeably reduced
- No over-correction
- Lines maintain natural appearance

---

### Test 2.3: Vignetting Correction

**Setup:**
- Use a RAW file with visible edge darkening (prime lens at wide aperture, e.g., Sigma 35mm f/1.4)
- Load portrait or well-lit scene

**Expected Behavior:**
- Before correction: corners/edges noticeably darker than center
- After correction: edge brightness more even across frame
- Correction is not excessive (edges should not become unnaturally bright)

**Verification Steps:**
1. Load portrait RAW with prime lens at wide aperture
2. Look at corner brightness, especially in sky or bright background
3. Compare corners to center brightness
4. Toggle vignetting on/off to see effect
5. Use Lens Correction Strength slider to verify gradual application

**Pass Criteria:**
- Vignetting noticeably reduced
- Corners match center brightness more evenly
- Correction looks natural, not blown out
- No halos or artifacts at correction boundaries

---

### Test 2.4: Correction Strength Multiplier

**Setup:**
- Load a RAW file with auto-applied lens correction
- Use the lens correction strength slider

**Expected Behavior:**
- At 0%: No corrections applied, image looks original
- At 50%: Corrections partially applied (subtle effect)
- At 100%: Full correction applied (current factory profile)
- Strength slider affects all active corrections proportionally

**Verification Steps:**
1. Load RAW with matched lens profile
2. Locate Recovery > Advanced Controls > Lens Correction section
3. Move strength slider from 0% to 100%
4. Observe gradual application of corrections
5. Verify distortion and vignette both scale together

**Pass Criteria:**
- Slider smoothly controls correction strength
- 0% produces original image
- 100% produces fully corrected image
- Intermediate values show gradual blend

---

### Test 2.5: Multiple Corrections Applied Together

**Setup:**
- Use a RAW file where factory profile has both distortion and vignetting (e.g., Canon EF 24-70mm)

**Expected Behavior:**
- Both distortion and vignetting corrections apply simultaneously
- Corrections work harmoniously without artifacts
- Correction summary badge shows both active (e.g., "Barrel (15%), Vignette (8%)")

**Verification Steps:**
1. Load RAW with factory profile containing multiple corrections
2. Check Advanced Controls badge shows both correction types
3. Visually verify both distortion and vignetting are corrected
4. Toggle strength slider to see both adjust proportionally

**Pass Criteria:**
- Both corrections visible in UI and visually
- Corrections don't interfere with each other
- Badge accurately lists all active corrections

---

## Part 3: UI Integration Tests

### Test 3.1: Advanced Controls Display

**Setup:**
- Load various RAW files (with and without matching profiles)

**Expected Behavior:**
- Files with matched profiles show green "Applied" badge in Recovery > Advanced Controls
- Files without profiles show no lens correction section
- Badge displays correction summary
- Lens correction section appears after lens metadata, before fusion analysis

**Verification Steps:**
1. Load RAW with matched profile
2. Navigate to Recovery tab
3. Click "Advanced Controls"
4. Scroll to lens correction section
5. Verify badge color (green), text, and position

**Pass Criteria:**
- Badge appears in correct location
- Badge styling is consistent with other UI elements
- No layout shift or visual distortion
- Text is readable and properly formatted

---

### Test 3.2: Strength Slider Responsiveness

**Setup:**
- Load RAW with auto-applied lens correction

**Expected Behavior:**
- Lens Correction Strength slider appears only if present and < 100%
- Slider updates smoothly and responsively
- Image updates in real-time as slider moves
- Strength percentage displays correctly (0-100%)

**Verification Steps:**
1. Load RAW with matched profile
2. Locate lens correction strength slider
3. Move slider left (decrease) and right (increase)
4. Watch image for real-time updates
5. Check that percentage value updates correctly

**Pass Criteria:**
- Slider responds immediately to input
- Image updates smoothly without lag
- Percentage value is accurate
- Slider has reasonable sensitivity (not too fast, not too slow)

---

### Test 3.3: Toggle Corrections On/Off

**Setup:**
- Load RAW with auto-applied lens correction

**Expected Behavior:**
- Corrections can be toggled on/off via applyLensCorrections flag
- Toggling produces immediate visual change
- Badge appearance updates when corrections disabled

**Verification Steps:**
1. Load RAW with matched profile
2. Check that corrections are initially on (badge visible)
3. Programmatically toggle colorAdjustments.applyLensCorrections = false
4. Verify badge disappears and image changes
5. Toggle back on, verify badge reappears

**Pass Criteria:**
- Toggling works correctly
- Visual feedback is immediate
- Badge state reflects correction state

---

## Part 4: Pipeline Integration Tests

### Test 4.1: Lens Corrections in Processing Order

**Setup:**
- Load RAW with auto-applied lens correction and other adjustments

**Expected Behavior:**
- Lens corrections applied in correct pipeline position (after Transform, before ISO Exposure)
- Distortion works correctly with crop/rotate
- Other adjustments (brightness, contrast, etc.) don't interfere with lens corrections

**Verification Steps:**
1. Load RAW with matched profile
2. Apply crop and rotate adjustments
3. Verify distortion correction still works correctly with modified geometry
4. Apply brightness/contrast adjustments
5. Verify all adjustments blend correctly

**Pass Criteria:**
- Distortion correction accounts for crop/rotate
- No visual artifacts at adjustment boundaries
- Final image looks correct with all adjustments combined

---

### Test 4.2: Performance Impact

**Setup:**
- Load multiple RAW files with lens corrections enabled

**Expected Behavior:**
- Processing performance acceptable with corrections enabled
- No noticeable lag or stutter when applying corrections
- Real-time preview updates smoothly

**Verification Steps:**
1. Enable lens correction strength slider
2. Move slider continuously (0-100%) while watching image
3. Time image render (should complete in < 500ms for typical RAW)
4. Check CPU usage in Activity Monitor
5. Compare performance with corrections on vs off

**Pass Criteria:**
- Processing completes in reasonable time
- No visible stutter or lag
- Performance difference minimal (< 10% overhead)

---

## Part 5: Edge Cases and Error Handling

### Test 5.1: Missing EXIF Data

**Setup:**
- Load a RAW file with corrupted or missing EXIF metadata

**Expected Behavior:**
- LensCorrectionManager.findMatchingProfile() returns nil gracefully
- No correction attempted
- Photo loads and processes normally
- No error messages or crashes

**Verification Steps:**
1. Load RAW with missing camera/lens EXIF
2. Verify photo loads without errors
3. Check that no lens correction appears
4. Process photo normally with other adjustments

**Pass Criteria:**
- Graceful handling of missing metadata
- No crashes or error messages
- Photo functionality unaffected

---

### Test 5.2: Invalid Profile Data

**Setup:**
- Manually corrupt lens-profiles.json or create profile with invalid parameters

**Expected Behavior:**
- Invalid profile data is skipped or ignored
- LensCorrectionManager falls back to factory profiles
- No crashes, graceful error handling
- User receives appropriate error message (if interactive)

**Verification Steps:**
1. Create profile with out-of-range parameters (distortion > 1.0, etc.)
2. Attempt to load RAW
3. Verify no crash occurs
4. Check that factory profiles still work
5. Verify console logs show error appropriately

**Pass Criteria:**
- Invalid data doesn't cause crash
- Fallback to valid profiles works
- Error is logged and reported

---

### Test 5.3: Very Wide or Very Telephoto Lenses

**Setup:**
- Load RAW from ultra-wide (14mm) and ultra-telephoto (400mm+) lenses

**Expected Behavior:**
- Corrections apply appropriately to extreme focal lengths
- Distortion correction doesn't over-correct at extremes
- Vignetting still looks natural

**Verification Steps:**
1. Load ultra-wide RAW
2. Verify correction looks reasonable (not over-corrected)
3. Load ultra-telephoto RAW
4. Verify distortion correction is subtle
5. Compare to standard focal lengths

**Pass Criteria:**
- Corrections scale appropriately for focal length
- No extreme artifacts at focal length extremes
- Visual quality maintained

---

### Test 5.4: User-Defined vs Factory Profile Priority

**Setup:**
- Create custom user profile with same camera/lens as factory profile
- Load RAW matching both profiles

**Expected Behavior:**
- User-defined profile takes priority over factory profile
- LensCorrectionManager.allProfiles correctly prioritizes user profiles
- Custom corrections apply instead of factory defaults

**Verification Steps:**
1. Create user profile for "Canon EF 24-70mm" with custom distortion
2. Load Canon RAW with 24-70mm lens
3. Verify user profile applies (not factory)
4. Check correction summary matches user profile parameters

**Pass Criteria:**
- User profiles correctly prioritized
- Custom corrections applied
- Factory profile not used

---

## Part 6: Compatibility Tests

### Test 6.1: Different Camera Manufacturers

**Setup:**
- Load RAW files from different camera brands with matched profiles

**Cameras to test:**
- Canon (EF and RF mounts)
- Nikon (AF-S lenses)
- Sony (FE mount)
- Fujifilm (X-mount)

**Expected Behavior:**
- Profile matching works correctly for all manufacturers
- Corrections apply appropriately per manufacturer's lens characteristics
- No cross-manufacturer false matches

**Verification Steps:**
1. Load Canon RAW with EF lens → verify Canon profile applies
2. Load Nikon RAW with AF-S lens → verify Nikon profile applies
3. Load Sony RAW with FE lens → verify Sony profile applies
4. Load Fujifilm RAW → verify match if factory profile exists

**Pass Criteria:**
- Correct manufacturer profiles apply
- No false cross-manufacturer matches
- All supported manufacturers work correctly

---

### Test 6.2: Older vs Newer Firmware

**Setup:**
- Load RAW files from same camera body with different firmware versions

**Expected Behavior:**
- Lens metadata consistent across firmware versions
- Profile matching works same for both
- Corrections apply identically

**Verification Steps:**
1. Load RAW from old firmware
2. Load same lens RAW from new firmware
3. Compare EXIF lens data
4. Verify same profile matches both
5. Compare visual corrections

**Pass Criteria:**
- Lens metadata extraction consistent
- Profile matching unaffected by firmware version
- Visual results identical

---

## Part 7: Regression Tests

### Test 7.1: Existing Functionality Unaffected

**Setup:**
- Load RAW files and apply existing color adjustments without lens corrections

**Expected Behavior:**
- All existing color adjustments work normally
- No performance degradation
- No visual changes to existing adjusted photos

**Verification Steps:**
1. Load RAW and apply brightness/contrast adjustments
2. Apply tone curves
3. Apply saturation/vibrance adjustments
4. Verify all work as before
5. Check image looks identical to prior version

**Pass Criteria:**
- All existing adjustments unaffected
- Performance acceptable
- Visual results match prior behavior

---

### Test 7.2: Backward Compatibility

**Setup:**
- Load project files from prior version (before lens correction feature)

**Expected Behavior:**
- Old project files load without errors
- lensCorrectionProfile field is nil/default
- Corrections don't apply to old projects
- User can manually apply if desired

**Verification Steps:**
1. Load old project file (prior to lens correction)
2. Verify all photos load normally
3. Check that no unexpected corrections apply
4. Verify old adjustments still in place
5. Optionally add lens corrections to previously edited photos

**Pass Criteria:**
- Old projects load without errors
- No unexpected corrections on old photos
- Manual correction application works on old projects

---

## Test Data & Resources

### Recommended Test Images

1. **Architectural Photos** — for distortion verification (straight lines)
2. **Portraits** — for vignetting verification (edge brightness)
3. **Grid Patterns** — for precise distortion measurement
4. **Landscapes** — for overall natural appearance testing
5. **High Contrast** — for chromatic aberration visibility (if implemented)

### Test Image Sources

- Use existing RAW library from various cameras/lenses
- Capture new test images with different lenses at known focal lengths
- Include both matched and unmatched lens/camera combinations

---

## Documentation & Reporting

### What to Document

When testing, document:
- Camera model and body firmware
- Lens model and any variations in metadata
- Focal length used
- Aperture used
- Expected factory profile (if any)
- Visual observations (before/after)
- Any artifacts or unexpected behavior
- Performance measurements

### Test Report Template

```
Test Date: [YYYY-MM-DD]
Tester: [Name]
Photoscope Version: [Version]

Test Case: [Test number and name]
Camera: [Camera model]
Lens: [Lens model]
Focal Length: [mm]
Aperture: [f/number]

Expected Result: [Description]
Actual Result: [Description]
Status: [PASS/FAIL]
Notes: [Any observations]
```

---

## Known Limitations & Future Improvements

### Current Limitations

1. **Zoom Lens Focal Length**: Factory profiles use mid-point focal length (e.g., 45mm for 24-70mm). Corrections are approximate across focal length range.

2. **Chromatic Aberration**: Currently not implemented in factory profiles. Could be added in future version.

3. **Camera-Specific Variations**: Some lenses have different optical characteristics depending on camera body. Current profiles are generic (best fit).

4. **Maker Note CA Data**: Canon and Nikon maker notes contain CA coefficients, but these are not currently parsed or applied.

### Future Enhancements

1. **Focal Length-Specific Profiles**: Store separate profiles for zoom lenses at different focal lengths.

2. **CA Application**: Parse and apply chromatic aberration from maker notes or factory profiles.

3. **Camera Body Variants**: Support camera-specific lens characteristics (e.g., crop vs full-frame impact).

4. **Profile Training**: Allow users to measure and train profiles from known test images.

5. **ML-Based Matching**: Use ML to match lens metadata to profiles (fuzzy matching beyond current string parsing).

---

## Conclusion

Lens Correction Profiles provide significant value for optical correction without requiring external libraries. Testing should focus on:

1. **Accuracy**: Profiles match the correct lenses
2. **Visual Quality**: Corrections improve image quality without artifacts
3. **Usability**: UI integration is smooth and intuitive
4. **Robustness**: Edge cases handled gracefully

All tests in this guide should pass for the feature to be considered production-ready.
