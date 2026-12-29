# Test record
Run `scripts/verify.sh` after npm ci in services/signalling and Flutter dependency resolution. It checks formatting, compiles TypeScript and Swift, runs the TLS relay integration test, two XCTest cases, Flutter analysis and three Flutter tests. It appends measured output or failure to [LATENCY.md](LATENCY.md). Native app builds are separate gates.

## Local environment and coverage
macOS 26.2 arm64, Xcode 26.5, Swift 6.3.2, Node 22.22.3, Flutter 3.44.2, Dart 3.12.2. Swift WebRTC 159.0.0 and Flutter WebRTC 1.8.0 resolved. iOS uses WebRTC-SDK 150.7871.09. Different native versions require interoperability testing.

- WSS uses a test-only self-signed certificate with an IP subject alternative name. Reject malformed rooms, third clients and a repeated answer. Time 100 sequential offer/answer exchanges using small test messages after one warm-up. Exclude TLS establishment. Earlier plain WS measurements used localhost only.
- Swift maps a negative-origin display, endpoint and out-of-bounds coordinates. Two native peers negotiate on one Mac, exchange 100 timed four-byte data messages after one warm-up, then pass synthetic NV12 buffers through real WebRTC. The test channel uses a negotiated ID. The apps use in-band channel creation. Test results cannot establish mobile interoperability.
- A single cold frame timed out. Send 20 frames at 40 ms intervals, allow 300 ms to drain, then measure 30 serial submissions to a 640×360 decoded frame callback. Timings include task resumption. No ScreenCaptureKit pixels, physical display or finger input are measured. Read nearest-rank p50 and p95 separately for each stage.
- Flutter tests exercise letterboxing, pillarboxing, invitation validation and the SHA-256 transcript vector. Analysis passed. The host bundle passed local signature verification. iOS simulator and Android debug builds completed. Android reported Java compatibility and plugin migration warnings.

## Physical gate still pending
Use a consenting operator, a trusted WSS certificate and test devices. Confirm no frames before approval. Reject once, then pair again. Check static first frame, corners, portrait and landscape, secure input denial, emoji, two-finger scroll, stop during input, permission withdrawal and sleep. Record device, OS, build, codec, network, resolution and frame rate. Film 30 touches and the resulting phone pixel changes at 240 fps. Multiply elapsed frame counts by 1000/240 ms and report p50/p95 and dropped attempts. Repeat on each target device and network. Current targets are under 50 ms LAN and under 150 ms favorable WAN. Neither has been verified.

The rebuilt Android APK passed apksigner v2 verification using the Android Studio bundled JDK. Both packaged builds are development artifacts.

## iPhone 17 Pro simulator · iOS 26.5
Run `flutter test integration_test/launch_test.dart -d SIMULATOR_ID -r expanded` inside apps/mobile. The 2026-12-28 debug run passed in six seconds. Tested launch, empty input, insecure scheme, malformed room, refused loopback connection, error display, close and cleared form. The six existing checks also passed. No live host was paired. Reinstall the normal lib/main.dart build after the test.

## Native Swift peer to iOS simulator
Run `scripts/simulator.sh <booted-simulator-UDID>` after npm ci in services/signalling. Set BRIDGE_SCREENSHOT to an absolute PNG path to retain the simulator frame. Rebuild and install the regular Flutter entry point afterward. Requires OpenSSL 3, Xcode, Node and Flutter.

2026-12-28, iPhone 17 Pro simulator, iOS 26.5. Both integration suites passed. An ephemeral loopback WSS relay used the actual signalling handler. A Node test adapter forwarded SDP between the native Swift test peer and WSS, comparing the independently computed transcript code against the Flutter test log before passing the answer to Swift. The initial DER trust import failed before connecting. The passing test scopes a certificate exception to the exact generated DER, loopback host and test port inside the integration process. No system trust was installed.

The app displayed moving 640×360 color bars. The Swift test verified center left and right clicks, separate pointer movement, Escape, ASCII A, globe emoji, ping and channel closure. No real desktop frames, manual host approval, system input injection, production host WebSocket client, physical phone or WAN were involved. Verify those separately.

## Automatic pairing
The packaged host launched its own loopback relay, produced a temporary QR and passed the invitation to the installed iPhone 17 Pro simulator build. After correcting the simctl launch option both sides displayed identical verification codes. Checked validation of malformed fingerprint fragments and normal unpinned invitations. Physical QR scanning and Wi-Fi operation remain untested.

## Live main display · 2026-12-28
The Accessibility switch appeared on while AXIsProcessTrusted returned false. Restarting alone did not resolve it. With owner authorization, removed the Bridge entry and added the exact packaged Bridge.app again. Both permission indicators then passed. Compared fresh codes and approved the attended session. The host showed Sharing main display and Control enabled. The simulator showed the controls gated by first-frame rendering and a live 1 ms application RTT. No test keystrokes or clicks were injected into the user's desktop. This verifies local screen streaming, not physical-device response time.

## Physical iPhone 15 Plus · 2026-12-28
Compiled release code for iOS. The signed rebuild ran out of disk space. Signed the successfully compiled app and frameworks using the Apple Development identity, Xcode-generated entitlements and the device-specific provisioning profile. Verified signature, profile membership and app installation via devicectl (Bridge 1.0.0 build 1). The profile expires 2027-01-04 at 12:24 UTC. iOS refused initial launch with a security error that includes developer trust as a possible cause. A working launch and physical latency have yet to be verified.

The later Xcode-signed release installed and launched on the iPhone 15 Plus. Updated invitation handling uses a direct connection for pinned local endpoints. Two error classification tests cover unreachable networks, TLS failures, timeouts, refused connections, negotiation and redaction. Flutter analysis and all five Dart tests passed. A same-Mac Dart client verified a generated LAN fingerprint and exchanged a test offer and answer. That test does not establish iPhone LAN reachability.

After the updated iPhone build launched and a fresh Wi-Fi invitation was scanned, the local listener accepted a remote LAN connection and the Mac host reported Sharing main display · Control enabled. Actual iPhone touch-to-display latency remains unmeasured. The earlier generic error did not identify a specific root cause.

## High resolution regression
Simulator test now sends synthetic frames using a 2560×1440 screen-content source and the same Sharp text sender configuration as the host. The iPhone 17 Pro simulator reported 2560×1440 after 1,281 ms and one sample of 1 ms RTT. Pinch enlargement exceeded 1×, fit and control mode restored the centered input position, and the Swift receiver validated mouse and keyboard events and disconnect. This measures the transport and renderer in a debug simulator, not text clarity or physical input latency.

Verified the physical iPhone 15 Plus reconnected after updating both apps. Sharp text reported matching capture and received dimensions of 2214 × 1440. Host indicated control enabled. Subjective clarity and sustained frame rate require separate evaluation.

## Build 3 · LAN
Native simulator session passed video and input at 2560 × 1440 with 1347 ms startup and 2 ms RTT before final UI edits. Final verification passed Flutter tests and local signalling checks with synthetic SDP, including ticket reuse rejection. Signatures checked for the Mac and device builds.

Pending physical checks
1. Pair and approve once. Toggle Wi-Fi off and back on, then lock and unlock within five minutes. Check fresh motion, no queued clicks and time to first new frame. Repeat beyond five minutes and after Mac Stop to confirm denial.
2. Rotate, compare fill and fit, test relative movement, secondary click, typing and backspace in a blank document.
3. Play a test sound. Switch output both ways, disconnect and check previous mute state. Enable device selection on the Mac, try both input sources in two apps and check what happens on phone unlock.

Build 3 installed and launched on the physical iPhone 15 Plus via devicectl. Mac host reported Screen Recording and Accessibility granted.

Physical pairing succeeded. Host confirmed control enabled and matching 2214 × 1440 received video at 10 ms RTT. Recovery, input gestures and media routing still need hands-on checks.

## Build 4 · Landscape
The Flutter widget test dragged the bar from top to bottom and back with a 1000-point desktop in a 600-point viewport. Both edge coordinates matched and the desktop received zero pan events. On hardware check the menu bar and Dock, tap a target after scrolling, then toggle Fit desktop and rotate.

## Build 5
Simulator Home and reopen passed. A separate 16-second SIGSTOP of the simulator client produced a host pause and automatic return with new receiver reports. Local signalling test interrupted a resume, rejected concurrent use and verified rotation. Via simulator, Core Audio confirmed the real iPhone as default input and AVFoundation read back its preferred camera. No audio or camera recording was performed. Device selection stayed on after Stop. Test physical lock and foreground separately.

## Gen 3
Run scripts/test-cloud.sh with PostgreSQL tools. Tests simulate two owners on a temporary isolated cluster and check anonymous grants and cross-owner visibility. See AMPLIFY.md.

## Cloud schema regression
PostgreSQL 14 local tests passed with two synthetic owners, an existing device before migration, owner isolation across eight tables, enrollment protection, invalid cross-owner key and metric links, expired and repeated approval, duplicate session denial, session history, key revocation, terminal session denial and account cleanup. No physical network changes or live user fixtures.

## Internet preview
Local SQL checks passed for owner isolation, expiry, replacement and one answer. Live anonymous metadata request returned HTTP 401. Flutter tests and Swift tests passed. Signed builds launched. Still need authenticated pairing, Mac approval, an independent cellular network, video and input verification.

## iPhone build 7 · Direct answer
Reproduced the Dart HTTP exception from mutating headers after request.add. The new loopback tests verify PATCH and POST body bytes, content type, length and PATCH-only Prefer. The cloud SQL suite and scripts/verify.sh passed including nine Flutter tests. A physical authenticated session requires a new paired run to verify.

## Direct pairing recovery · build 8
An isolated temporary account on the production Amplify backend paired the Mac with an iOS simulator using direct internet mode. Verified matching codes, explicit approval, new video frames and receiver reports. Repeated with the phone signing in before the host published its invitation. Stopped the session and confirmed deletion of the test identity. Both peers shared one Mac's network. This does not measure cellular traversal.

Use BRIDGE_TEST_STUN=1 swift test --filter DirectTests in apps/macos-host for an optional live public-candidate check. The normal test suite exercises a simulated timeout and delayed offer. For carrier validation, leave the Mac online, switch the paired physical iPhone to cellular and compare both invitation codes before allowing control. Record the last visible phase if a code is missing.
