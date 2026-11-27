# BO1 iOS Native Research

**Goal:** investigate a native iOS implementation path for a Zombies-only experience, without relying on an Xbox 360 emulator.

> This repository is an early engineering scaffold. It does not contain Call of Duty source code or game assets, and it does not currently run BO1. No compatibility or playable-build claim is made.

## Current scope

1. Establish a Swift package for platform-independent engine foundations.
2. Add a minimal MetalKit rendering sample for iOS.
3. Run automated Swift tests on GitHub Actions.
4. Research legal, documented file-format compatibility before attempting to load external game data.

## Repository layout

- `Sources/BO1Core/` — platform-independent engine configuration and core types.
- `Tests/BO1CoreTests/` — unit tests for the core.
- `iOSApp/` — illustrative SwiftUI + MetalKit host and shader; not yet an Xcode app target.
- `.github/workflows/` — continuous integration.

## Build the core

Requires Swift 5.9 or newer:

```sh
swift test
```

The GitHub Actions workflow runs this command on macOS.

## Important limitations

- Metal is a graphics API, not an Xbox 360 compatibility layer.
- An ISO/XEX or PC data folder is not source code.
- A native implementation would require substantial engine research/reimplementation and lawful access to any required game data.
- The iOS rendering sample is only a graphics smoke test, not a game or BO1 port.

## Technical reference

Apple's MetalKit documentation explains the `MTKView` rendering lifecycle:
https://developer.apple.com/documentation/metal/using-metal-to-draw-a-view%27s-contents
