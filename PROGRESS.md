# Development checklist
- [x] Monorepo, local engineering guide, decision log and versioned protocol.
- [x] Swift menu bar bundle, Flutter app for iOS and Android, ephemeral WSS relay.
- [x] Compile the host, iOS simulator and Android debug app. Run the [local suites](docs/TESTING.md) and record [stage timings](docs/LATENCY.md).
- [x] Implement approval, main display capture, Flutter renderer, separate pointer and reliable channels, clicks, scrolling, text and eight special keys.
- [ ] Validate attended Mac-to-phone operation, static first frame, rejection and immediate teardown on physical hardware. This blocks milestone acceptance.
- [ ] Finish drag, trackpad, zoom, keyboard coverage and latency profiling.
- [ ] Complete [phases 4–8](ROADMAP.md) including accounts, TURN, multiple devices, productivity, AI and release review.

See [open issues](docs/KNOWN_LIMITATIONS.md) and [decisions](decision.md). No persistent device enrollment or public server deployment. macOS permissions were requested for the local Bridge build.

- [x] iPhone 17 Pro simulator on iOS 26.5 passed launch, invitation validation and failed connection recovery.

- [x] Native Swift test peer to iOS simulator passed encrypted signalling, pattern video, control message checks and disconnect. See docs/TESTING.md for scope.

- [x] Verified real Mac main display capture and first-frame rendering on the local iPhone simulator. Both permissions recognized after refreshing the Accessibility entry for the exact build.

## Local quality update
- [x] Host v0.2.0 and iPhone build 2 installed. Sharp text default, Smooth motion and Data saver options. Screen Recording and Accessibility refreshed with approval.
- [x] Full resolution simulator integration, pinch zoom and input regression. Five Flutter tests and static analysis passed. See docs/TESTING.md and docs/LATENCY.md.
- [ ] Keep WAN work deferred until local quality is accepted. Android debug APK predates these mobile changes.

## Build 3
Updated Mac host launched. Signed development iPhone package staged. LAN resume, landscape, trackpad, typing and experimental media controls implemented. Installed and launched on the iPhone 15 Plus. Live video and control channel confirmed. Recovery and media tests pending. See docs/TESTING.md.

## Build 5
Mac and iPhone updated. Automatic simulator recovery and device preference readback passed. Physical lock recovery and actual media in third-party apps remain unverified.

## AWS development backend
Gen 3 configuration added for private authentication and owner-scoped device inventory. No WAN transport changes.

## Cloud schema
Added seven tables alongside devices, enforced identity references, and tested key revocation and tenant isolation locally. Native app integration and live enforcement remain open.

## Direct internet preview
Installed Mac and iOS clients with Amplify sign-in and direct ICE. Live account pairing and cellular video unverified.

Build 7 installed with the answer upload fix. Cellular video remains unverified.

Build 8 verified production signalling from Mac to simulator in both start orders. Physical carrier test pending. See docs/TESTING.md.
