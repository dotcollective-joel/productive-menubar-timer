# ProductiveTimer

Native macOS menu-bar app for managing Productive time entries and timers.

## Requirements

- macOS 14 Sonoma or newer
- For source-level builds: Swift 5.10 (ships with Command Line Tools)
- For full IDE experience: Xcode 15+ (needed to actually run a GUI app with menu-bar behaviour)

## Build & run

### Option A — Swift Package (CLI, no Xcode)

```sh
swift build
./build-app-bundle.sh         # wraps the executable into ProductiveTimer.app
open ProductiveTimer.app
```

This produces a `.app` bundle with `LSUIElement = YES` so the app lives in the menu bar (no Dock icon).

### Option B — Xcode project (recommended for development)

Once full Xcode is installed:

```sh
brew install xcodegen
xcodegen generate
open ProductiveTimer.xcodeproj
```

## First-run setup

1. Generate a personal API token in Productive: **Settings → API integrations → Generate new token**.
2. Find your **Organization ID** in the URL of any Productive page (`app.productive.io/<ORG_ID>/...`).
3. Launch ProductiveTimer; the onboarding screen asks for the token, organisation ID, and your email so it can resolve your `person_id`.

The token is stored in `~/Library/Application Support/ProductiveTimer/credentials.json` (perms `0600`, owner-only). The organisation ID and resolved person ID are in `UserDefaults`.

## Testing

Tests use [Swift Testing](https://developer.apple.com/xcode/swift-testing/). The framework ships with full Xcode but not with the Command Line Tools alone, so `swift test` requires a full Xcode install:

```sh
swift test
```

Once Xcode is installed, point Swift at it before testing:

```sh
sudo xcode-select -s /Applications/Xcode.app
swift test
```
