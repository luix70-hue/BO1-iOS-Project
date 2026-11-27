# BO1 iOS Native Port Research

**Target:** investigate a native iOS implementation path for a Zombies-only Black Ops 1 experience on iPhone. The project is focused on native adaptation and clean-room engineering research, **not Xbox 360 emulation**.

> Status: early prototype and research scaffold. This repository does not contain Call of Duty source code or original game assets, and it does not currently run Black Ops 1. A playable native port is not guaranteed.

## Direction

The intended direction is to investigate whether the relevant game systems can be lawfully and technically reimplemented or adapted for iOS:
- Native iOS application using Swift / SwiftUI.
- Metal for graphics rendering on Apple GPUs.
- C/C++ and ARM64-compatible implementations where appropriate.
- Research into documented and legally accessible resource formats.
- A Zombies-only scope, subject to technical feasibility and rights.

Metal is the iOS rendering backend. It does not execute Xbox 360 Xenos commands, PowerPC code, or an Xbox 360 ISO by itself.

## Important distinction: a native port is not an ISO launcher

An Xbox 360 ISO is not source code and cannot simply be converted into an iOS app. A native port would require substantial work to understand and reimplement engine behavior, translate or replace platform-specific systems, and handle game data in a lawful way. Possessing a game image alone does not provide the original source code or make this possible.

This repository will not include copyrighted game code, maps, textures, audio, executable files, or other proprietary assets. Development should use original test assets and legally usable documentation/data.

## Native gameplay systems in progress

- `ZombiesRoundDirector` manages round number, remaining targets, round completion, configurable progression, and a target-count cap.
- `EnemySpawnDirector` issues timed spawn tickets, enforces a configurable active-enemy cap, and releases capacity as encounters are completed.
- `ZombiesGameSession` connects round progression with spawn scheduling and exposes a compact session state for the game layer.
- `EntityWorld` stores original 3D entity transforms and integrates simple linear velocity with bounded frame steps.
- `ZombiesRuntime` connects spawn tickets to placeholder 3D entities and ties entity removal to round progress.
- `WaypointNavigator` follows supplied XZ-plane waypoint routes; `ZombiesRuntime` can assign routes to active placeholder entities and update their positions and facing.
- `ZombiesMapCatalog` lists the ten classic BO1 Zombies maps and their release packs; `ZombiesMapSelection` tracks a selected map (Kino by default). This is a metadata/selection layer only, not the actual maps, geometry, or original assets.
- Its rules are original prototype logic with unit tests; they are not claimed to match BO1's proprietary implementation.
- This work does not use an ISO, disc reader, or Xbox 360 emulator.

## Current prototype

The repository currently contains early engine foundations and a Metal rendering experiment:
- `Sources/BO1Core/` — platform-independent math, camera, movement, collision, geometry, and prototype-level code.
- `Tests/BO1CoreTests/` — unit tests for core systems.
- `iOSApp/` — SwiftUI / MetalKit host and rendering code.
- `project.yml` — XcodeGen project configuration.
- `.github/workflows/` — automated build and test workflow.

The room/geometry scene is only a renderer and engine test. It is **not** a BO1 map, and the project has not yet demonstrated BO1 file compatibility or a playable match.

## Research milestones

1. Verify that the current Swift package and iOS app target compile in CI.
2. Document the iOS runtime architecture and separate platform-independent systems from Apple-specific code.
3. Build a small, original test scene and validate Metal rendering, input, collision, and audio.
4. Research publicly documented file formats and lawful compatibility approaches; do not assume an ISO can be loaded directly.
5. Define compatibility requirements for game systems before attempting any original-game data integration.
6. Evaluate feasibility and performance on the target iPhone before making any playable-port claims.

## Build the core

Requires Swift 5.9 or newer:

```sh
swift test
```

The GitHub Actions workflow is intended to run core tests and build the iOS Simulator target. A successful core test run alone does not prove the iOS app builds or that BO1 runs.

## Honest status

- No Xbox 360 emulator is being built as the target architecture.
- No ISO/XEX loader for BO1 exists in this project yet.
- No original BO1 assets or source code are included.
- No verified playable BO1 build exists yet.
- Native compatibility is a research goal, not a proven outcome.

## Technical reference

Apple Metal documentation: https://developer.apple.com/documentation/metal
