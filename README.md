# Photoscope

Photoscope is a native macOS photo editing and metadata workflow app built with SwiftUI, Core Image, ImageIO, Vision, and Core Location. It focuses on RAW/JPEG inspection, non-destructive adjustment state, metadata editing, scopes, culling, batch export, lens/camera profile helpers, and RAW recovery tooling.

## Current Status

This is an early open-source release. The app builds locally and is useful for experimentation, but some workflows are still evolving and should be treated as pre-1.0.

## Requirements

- macOS with the macOS 26 SDK available
- Xcode capable of building a macOS 26 SwiftUI app
- Optional: `exiftool` for RAW preview and metadata fallbacks

Install the optional `exiftool` dependency with Homebrew:

```sh
brew install exiftool
```

Photoscope looks for `exiftool` at:

- `/opt/homebrew/bin/exiftool`
- `/usr/local/bin/exiftool`
- `/usr/bin/exiftool`

## Build

Open `Photoscope.xcodeproj` in Xcode and build the `Photoscope` scheme, or run:

```sh
xcodebuild -scheme Photoscope -configuration Debug -destination 'generic/platform=macOS'
```

The project is configured without a checked-in Apple Developer Team ID. If Xcode asks for signing details, set your own team in Signing & Capabilities or use local/ad-hoc signing for development.

## Privacy

Photoscope works with local image files selected by the user. It reads image pixels and metadata, may cache thumbnails/previews in the user's cache directory, and may persist app metadata such as library indexes, export presets, and reverse-geocoding cache entries in Application Support.

Reverse geocoding uses Apple's platform geocoder when the user asks the app to resolve GPS coordinates into place names. Image files and metadata are otherwise processed locally by the app and system frameworks.

## RAW And `exiftool`

Most RAW handling uses macOS ImageIO/Core Image APIs. Some formats, especially Panasonic RW2 variants, may need `exiftool` to extract embedded previews or metadata that ImageIO does not expose.

`exiftool` is not bundled in this repository. If a future distribution bundles it, the distribution must include the appropriate exiftool license and attribution.

The app's sandbox setting is currently disabled because the RAW fallback launches a user-installed `exiftool` process. A hardened public distribution should revisit this and either add the right sandbox exceptions or make the fallback optional.

## Repository Notes

- `build/`, Xcode user state, `.DS_Store`, and local assistant/tool state are ignored.
- Test and implementation notes are included for camera, lens, maker-note, and RAW processing areas.
- No sample photos are included.

## License

Photoscope is released under the MIT License. See `LICENSE`.
