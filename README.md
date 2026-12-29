# Bridge · Mac on iOS

Control your Mac from an iPhone on a trusted Wi-Fi network or try [experimental direct internet pairing](docs/INTERNET.md). Bridge streams the main display through WebRTC and sends taps, pointer movement and keyboard input back to the Mac. Pair with a QR code and approve the session on the Mac.

**Development preview** · macOS 14+ · Swift 6 · Flutter · Node.js 22

> Use Bridge on a private LAN. Anyone you approve can see the desktop, click and type. Keep the Mac awake and signed in. Internet mode requires matching codes and approval on the Mac. Unattended access is unavailable.

## What works

| Feature | Current behavior |
| --- | --- |
| Live desktop | Sharp text profile targets 1440p at up to 30 fps. Actual dimensions depend on the display. |
| Touch and trackpad | Tap to click, hold for secondary click, or switch to relative pointer movement. |
| Landscape | Fill the width and drag the right scrollbar to reach the menu bar or Dock. Fit shows the whole desktop. |
| Keyboard | Type directly and send supported special keys from the toolbar. |
| Session recovery | A still-running client can reconnect for up to five minutes after interruption. Simulator recovery tested. Physical lock recovery needs validation. |
| Audio and devices | Experimental phone playback, default microphone selection and camera preference through Apple Continuity. Mac apps can override these settings. |

The primary target is iPhone. The Flutter project also contains an Android target. Feature parity has not been verified.

## Quick start

Install Xcode with its command-line tools, Flutter 3.44.2 with Dart 3.12.2, CocoaPods, Node.js 22 and npm. The Mac host looks for Node at `/opt/homebrew/bin/node` or `/usr/local/bin/node`.

### 1. Build the Mac host

```sh
git clone https://github.com/SUMITDROY/MAC-on-IOS-.git
cd MAC-on-IOS-
(cd services/signalling && npm ci)
(cd apps/mobile && flutter pub get)
./scripts/mac.sh
open apps/macos-host/.build/debug/Bridge.app
```

The build script packages a local signalling helper and signs the app ad hoc by default. For a stable development identity, see [Mac signing and permissions](docs/MACOS_SETUP.md). Grant Bridge Screen & System Audio Recording and Accessibility in System Settings, then reopen it if prompted.

### 2. Run on iPhone

Connect and unlock your iPhone, enable Developer Mode if required, and run the following from the repository root.

```sh
cd apps/mobile
(cd ios && pod install)
open ios/Runner.xcworkspace
flutter devices
```

In Xcode select **Runner → Signing & Capabilities**, choose your team and set a unique bundle identifier if needed. Run on your iPhone from Xcode or use `flutter run -d DEVICE_ID` with the ID from Flutter. Allow local network access and camera access for QR scanning. Keep your team setting local using the [mobile signing guide](apps/mobile/README.md).

For a simulator, install the client on one booted iPhone simulator using `flutter run -d DEVICE_ID`, then choose **Connect iPhone Simulator** on the Mac. Keep the original bundle identifier for this path.

### 3. Pair and control

1. Choose **Create Wi-Fi invitation** in Bridge on the Mac.
2. Scan the QR code in Bridge on the phone within two minutes.
3. Compare all ten characters on both screens. Approve only a matching code. Reject unexpected requests.
4. Use the phone toolbar to switch between trackpad, keyboard, zoom and fit. Two fingers scroll inside a Mac app. The right-edge bar moves only the local view.
5. Use **Stop / Reject** on the Mac to end access immediately.

## Reconnection and privacy

Local pairing pins the temporary TLS certificate from the invitation. After approval, Bridge keeps a rotating recovery ticket in memory. Reopen the app on the same network within five minutes. If either process exits, the Mac stops sharing, or recovery expires, pair again. iOS may suspend apps while minimized or locked. The Mac cannot stream during sleep.

The Mac remembers **Allow microphone and camera selection** until you turn it off. This setting applies to approved sessions. For phone input, choose the iPhone in the Bridge devices menu and check the destination app’s input picker. [Apple Continuity Camera](https://support.apple.com/en-us/102546) may require you to lock and mount the phone. Bridge does not install a virtual camera driver.

Read the [security model](SECURITY.md), [known limitations](docs/KNOWN_LIMITATIONS.md) and [troubleshooting guide](docs/TROUBLESHOOTING.md) before using sensitive applications.

## Architecture

```mermaid
flowchart LR
    Phone["Flutter iPhone client"] <-->|"Pinned WSS"| Helper["Local Node helper"]
    Helper <-->|"Session messages"| Mac["SwiftUI Mac host"]
    Mac -->|"WebRTC desktop video"| Phone
    Phone -->|"WebRTC input events"| Mac
```

The local helper exchanges session descriptions. Desktop media flows directly between peers. No hosted service is needed for LAN pairing.

## Verification

Run from the repository root after installing dependencies.

```sh
./scripts/verify.sh
# Optional integration test with one booted simulator
xcrun simctl list devices booted
./scripts/simulator.sh SIMULATOR_UDID
```

Verification checks signalling, Swift tests, Flutter analysis and widget tests. It appends measurements to [the latency log](docs/LATENCY.md). A physical iPhone 15 Plus session received 2214 × 1440 video with a 10 ms round-trip sample on build 3. Round-trip time excludes encoding, decoding and display delay. See [test methodology](docs/TESTING.md) for coverage and remaining hardware checks.

## Project map

| Location | Purpose |
| --- | --- |
| [apps/macos-host](apps/macos-host) | SwiftUI host, ScreenCaptureKit, WebRTC and input |
| [apps/mobile](apps/mobile) | Flutter client and platform integrations |
| [services/signalling](services/signalling) | Local pairing helper, optional server and tests |
| [scripts](scripts) | Packaging, verification and simulator integration |
| [docs](docs) | [Mobile setup](docs/FLUTTER_SETUP.md), [protocol](docs/PROTOCOL.md) and [media](docs/WEBRTC.md) |

[Architecture](ARCHITECTURE.md) · [Roadmap](ROADMAP.md) · [Progress](PROGRESS.md) · [Engineering guide](skills.md) · [Project index](memory.md) · [Decision log](decision.md)

## AWS development backend
[Amplify Gen 3 setup and database tests](docs/AMPLIFY.md) cover private sign-in and the [eight-table database schema](docs/DATABASE.md). Both native apps also offer experimental account-based direct internet pairing.
