# Native iOS Port Architecture (Research Draft)

## Goal and constraints

Explore a native iOS implementation path for a Zombies-only experience inspired by the technical behavior of Black Ops 1. This is a feasibility project, not a working port. Do not include proprietary source code, extracted copyrighted assets, or executable game data in this repository.

An Xbox 360 ISO is a disc image, not portable source code. It cannot be loaded by Metal or compiled into an iOS app. A true native port would require either authorized source-code access or a substantial clean-room reimplementation plus lawful, compatible data access. Without those, exact BO1 compatibility cannot be promised.

## Proposed module boundaries

### 1. Platform layer
- iOS lifecycle, app state, file-picker integration, touch input, audio output.
- Keep UIKit, SwiftUI, MetalKit, and AVFoundation behind platform-facing interfaces.

### 2. Core runtime
- Fixed-step simulation clock.
- Entity and component model, deterministic update loop, scene lifecycle.
- Input abstraction independent of touch controls.

### 3. Rendering
- Metal device, command queue, render pipeline, resource lifetime management.
- Camera, mesh/material abstractions, visibility and frame pacing.
- No attempt to execute Xbox 360 Xenos command streams; Metal is a native rendering backend.

### 4. Gameplay systems
- Original, independently implemented player movement, collision, interaction, enemy AI, round progression, and weapon behavior.
- Use placeholder/original test content until rights and compatibility are established.

### 5. Resource system
- Versioned, documented project-owned test bundle format first.
- Validate file size, bounds, offsets, compression, and malformed input safely.
- External file selection must not imply support for ISO, XEX, or BO1 proprietary formats.

### 6. Audio
- Abstract sound events and spatial audio behind an iOS audio backend.

## Suggested implementation order

1. Verify current Swift package and iOS app builds in CI; fix CI cancellation/ configuration before expanding code.
2. Define interfaces for platform, core runtime, renderer, resources, and audio.
3. Add tests for resource parsing using a tiny project-owned sample format.
4. Render a project-owned test scene and verify input, collision, and audio on device.
5. Conduct a documented feasibility review of any lawful game-data compatibility path before implementing proprietary-format support.

## Acceptance criteria

- Every milestone has a reproducible test.
- Distinguish code written, compiled, tested, and playable.
- Do not describe a prototype scene as BO1.
- Do not claim ISO/XEX support until a tested implementation exists.
- Do not promise performance on iPhone 12 mini without device measurements.

## Current status

This document is an architecture proposal only. It does not add an ISO loader, game compatibility, or a playable BO1 build.