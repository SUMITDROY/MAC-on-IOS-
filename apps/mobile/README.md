# Bridge mobile client

The Flutter client displays a Mac screen and sends input over WebRTC. Start with the [pairing guide](../../README.md) and [device setup](../../docs/FLUTTER_SETUP.md).

Run these commands in this directory with Flutter and Xcode installed.

```sh
flutter pub get
flutter analyze
flutter test
flutter devices
```

Select a device with `flutter run -d DEVICE_ID`. For physical iOS signing, set `DEVELOPMENT_TEAM = YOUR_TEAM_ID` in the ignored `ios/Flutter/Signing.local.xcconfig` and choose a unique bundle identifier if required. Keep provisioning profiles and private keys outside the repository.

The main entry point is [main.dart](lib/main.dart). [link.dart](lib/link.dart) manages pinned signalling, WebRTC and reconnection. [desktop_scroll.dart](lib/desktop_scroll.dart) moves the viewport locally. The [iOS app delegate](ios/Runner/AppDelegate.swift) handles audio playback and simulator invitations.
