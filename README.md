# LUVZY Flutter

The mobile app uses the LUVZY Laravel API for authentication, profiles, chat, wallet, notifications, calls and host workflows. It uses Laravel Reverb for real-time events and Agora for call media. Payment gateway and payout provider integration are outside the current production audit.

## Toolchain

This checkout is pinned to Flutter **3.32.8** / Dart **3.8.1** for the available Intel macOS 13 host. The host's global Flutter 3.44.9 requires macOS 14, so use the pinned SDK in `~/development/flutter-3.32.8`. The expected version is in `.flutter-version`. Xcode and CocoaPods are unavailable on the audit host; iOS builds and device tests have not been verified.

## Development and checks

```sh
cd luvzy-app
export PATH="$HOME/development/flutter-3.32.8/flutter/bin:$PATH"
flutter pub get
flutter run
flutter analyze --no-pub lib test integration_test
flutter test --no-pub --concurrency=1
```

Configure the backend base URL and real-time service for the target environment before running on a device. Do not use production user data in a development build.

## Android build

```sh
flutter build apk --debug
bash tool/build_android_release.sh
```

Flutter 3.32.8 writes dev-only `integration_test` into its generated Android plugin registrant while the release Gradle configuration excludes the plugin. The release script runs `flutter pub get`, removes dev-plugin entries from that ignored generated file, then builds with `--no-pub`. It keeps all production plugin registrations; a release build produced with the registrant deleted is invalid even if compilation succeeds.

The resulting APK is `build/app/outputs/flutter-apk/app-release.apk`. It is **not a publishable store artifact**: `android/app/build.gradle.kts` still uses debug signing and the default `com.luvzy.luvzy_app` application ID. The owner must set the final package ID and secure release signing, then verify installation and the critical workflows on Android devices. No Android device or emulator was available in this audit. iOS release configuration and builds also require an Apple toolchain and owner credentials.

The [production audit report](../docs/ai/production-audit-final.md) records the verified tests, runtime gaps and launch blockers.
