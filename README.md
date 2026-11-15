# LUVZY Flutter

Static Flutter adaptation of the mobile-only LUVZY v23 HTML prototype. Every profile, message, story, coin, call and withdrawal is fictional and local. No API calls, remote chat, real calls, push notifications, payment processing or payouts are implemented.

## Toolchain

Pinned to Flutter stable **3.32.8** / Dart **3.8.1** (x64), selected for Intel macOS 13 compatibility. Official x64 release archive SHA-256: `8bc345f85565346a02b2afa190a58bba5f1ee17aa64233f595c4e8e319efa23d`. The host has macOS 13.7.8, Temurin Java **17.0.20+8**, Android SDK platforms 34–36, Android build tools 35.0.0 and NDK 27.0.12077973. Android package ID is `com.luvzy.luvzy_app`, minimum API 23, target API 35. Flutter 3.44.9 currently installed globally requires macOS 14, so the pinned SDK is installed separately under `~/development/flutter-3.32.8`. Xcode and CocoaPods are not installed; iOS builds cannot be verified here. The checked-in `.flutter-version` records the expected SDK.

## Run

```sh
cd /Users/edisonkpaul/Documents/Own/luvzy/luvzy-app
export PATH="$HOME/development/flutter-3.32.8/flutter/bin:$PATH"
flutter pub get
flutter run
```

Android builds:

```sh
flutter build apk --debug
flutter build apk --release
```

For iOS, install Xcode compatible with the host macOS, then run `flutter run -d <ios-device-or-simulator>` or `flutter build ios --debug --no-codesign`.

Built APKs are written to `build/app/outputs/flutter-apk/app-debug.apk` and `app-release.apk`. The release manifest requests `CAMERA` only and marks camera hardware optional; it contains no network, microphone, or external-storage permission. The local release build uses Flutter's debug signing config and is for development only.

## App areas

Welcome/authentication, discovery, profile details, likes/matches, local chat, role-specific home and calls, stories, notifications, coin wallet, simulated earnings/withdrawals, profile editing, preferences, safety and help. See [PROTOTYPE_PARITY.md](PROTOTYPE_PARITY.md) for source inventory and implementation mapping.

## Local assets and privacy

The logo, welcome video/poster, eight embedded profile portraits and 15 unique story photos are bundled. The app does not request backend credentials or make API calls. Local preferences can contain demo profile details, chats and wallet state; phone contact is kept in memory only. Preferences are not encrypted. Clear app storage to reset. Never use real bank details, payments, or sensitive personal information in this prototype.
