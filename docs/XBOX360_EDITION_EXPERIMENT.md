# Night Shift — Xbox 360-style Experimental Track

This branch is an isolated research track. The existing `main` branch remains unchanged.

## Objective

Prototype an original iOS game runtime with the feel and technical structure of a seventh-generation console game: fixed-step simulation, streamed level chunks, mesh/material assets, skeletal-animation-ready entities, spatial audio, controller-style input, and a native Metal renderer.

This is not a BO1 port and does not contain Treyarch code or game data.

## Important technical reality

An Xbox 360 disc image is not source code and cannot be converted directly into an iOS app. Xbox 360 executables and assets target different hardware, APIs, and runtime assumptions. iOS uses ARM64 and Metal; Xbox 360 used PowerPC and its own graphics/audio systems. A native iOS app cannot simply load an Xbox 360 executable or render its GPU commands.

## Experiment milestones

1. **Console-style runtime foundation**
   - Fixed simulation tick separate from render frame rate.
   - Explicit scene/resource lifecycle.
   - Controller-like input abstraction mapped to touch controls.
2. **Streaming world prototype**
   - Original test map divided into independently loadable chunks.
   - Background loading with strict memory budgets.
   - Collision boundaries and deterministic spawn points.
3. **Native renderer**
   - Metal render pipeline, depth testing, material parameters, dynamic lighting.
   - Level-of-detail and visibility culling for iPhone-class hardware.
   - Resolution and frame-time settings measured on the target device.
4. **Original test assets**
   - Project-created geometry, textures, animation, audio, and UI.
   - No extracted game files or proprietary source.
5. **Validation**
   - Unit tests for parsers and resource bounds.
   - CI build and on-device performance measurements.
   - Never label a feature supported until it has been built and tested.

## Disc-image boundary

This prototype will not decrypt, bypass disc security, extract proprietary BO1 content, or package copyrighted game assets. If a lawful, documented interoperability route becomes available, it must be reviewed separately before implementation. A filename ending in `.iso` is not proof that its contents are readable or compatible.

## First technical target

Build a small original test level that demonstrates:
- a streamed corridor and two connected rooms;
- one original animated enemy;
- one interactable machine;
- controller-style movement and camera look;
- a stable FPS/frame-time overlay;
- quality presets that stay within measured device memory and thermal limits.

## Status

Research plan only. No Xbox 360 ISO, XEX, BO1 asset, or game compatibility has been implemented or verified.
