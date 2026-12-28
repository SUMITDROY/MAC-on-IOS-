# Phone and tablet client
Use Flutter 3.44.2 and Dart 3.12.2. From apps/mobile run `flutter pub get`, `flutter devices` and `flutter run -d DEVICE_ID`. For iOS use CocoaPods, open ios/Runner.xcworkspace and select your signing team before device deployment. Permit local network access. Simulator builds use `flutter build ios --simulator --no-codesign`. Android uses `flutter build apk --debug` with the Android SDK and JDK 17 or compatible tooling.

flutter_webrtc 1.8.0 still uses the Kotlin Gradle plugin. Recheck built-in Kotlin compatibility before upgrading Flutter. Debug signing is for development only. Do not distribute generated builds.

The local pairing build adds mobile_scanner 7.5.1. Camera permission is requested for QR scanning. On a simulator use the Mac's Connect iPhone Simulator action with one booted simulator and the current iOS build installed. No camera is needed for this path.
