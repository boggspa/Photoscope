# Contributing

Thanks for taking an interest in Photoscope.

## Development

1. Use a recent Xcode with the macOS 26 SDK.
2. Open `Photoscope.xcodeproj`.
3. Build the `Photoscope` scheme.
4. Install `exiftool` with Homebrew if you are testing RAW fallback behavior.

```sh
brew install exiftool
```

## Pull Requests

- Keep changes focused and explain the user-facing behavior being changed.
- Include build results from `xcodebuild -scheme Photoscope -configuration Debug -destination 'generic/platform=macOS'`.
- Do not commit local build output, `.DS_Store`, Xcode user state, private notes, image libraries, or personal credentials.
- Do not include test photos unless they are clearly licensed for redistribution.

## Security And Privacy

Avoid adding network services or telemetry without clear documentation and user control. Photo metadata can contain sensitive information such as GPS coordinates, camera serial numbers, and creator/copyright fields.
