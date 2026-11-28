# Verification log

## M3 member safety and account closure (2026-11-19, pinned Flutter 3.32.8)

- `dart format --output=none --set-exit-if-changed lib test integration_test` — PASS (0 changed).
- `flutter analyze` — PASS, no issues.
- `flutter test` — PASS, 178/178 (147 kept; 31 added in `test/safety_test.dart`: repository paging/unblock/report 201, 200 and 422/closure 200 and 422, blocked-list controller paging and the unblock page shift, discovery reload on unblock, 401 "not active" sign-out with notice at runtime and at startup, plain 401 without notice, Safety screen data/empty/error/load-more/unblock, report sheet with category + details + block, duplicate and 429, delete-account dialog (DELETE gate, success, 422, cancel), delete local data, sign-in notice, Help note).
- `flutter build apk --debug` — PASS.
- `integration_test/app_journeys_test.dart` rewritten for the OTP, register and setup flow with a scripted transport. `flutter test integration_test/...` cannot run without a device ("No supported devices connected"); a temporary copy under `test/` passed as a widget test and was removed.
- Device/emulator run, iOS build and live backend traffic — NOT RUN.

## M2 real API for discovery, chat, stories, earnings and profile (2026-11-19, pinned Flutter 3.32.8)

- `dart format --output=none --set-exit-if-changed lib test integration_test` — PASS (0 changed).
- `flutter analyze` — PASS, no issues.
- `flutter test` — PASS, 147/147 (65 from M1 kept; 82 added: multipart/PUT/DELETE/list-query transport incl. a real loopback multipart body, explore pagination and filters, interactions, chat send/poll/pause/extension, story upload request shape, comments, earnings parsing and withdrawal idempotency, profile update/photo/presence, and a render + error-state widget test for Home, Explore, Discover, Likes, Profile detail, Chats, Thread, Earnings, My profile, Edit profile and Setup).
- `flutter build apk --debug` — PASS.
- Widget tests use the Ahem test font, which is wider than the real font; dense rows (Home active tiles, Earnings cards) call `ignoreTestFontOverflow()` in `test/support/harness.dart`. Check those rows on a device.
- `integration_test/app_journeys_test.dart` was stale at this point (updated in M3).
- Device/emulator run, iOS build and live backend traffic — NOT RUN.

## M1 wallet, Razorpay and Agora wiring (2026-11-19, pinned Flutter 3.32.8)

- `flutter pub get` — PASS.
- `dart format --set-exit-if-changed lib test` — PASS (0 changed).
- `flutter analyze` — PASS, no issues.
- `flutter test` — PASS, 65/65 (baseline 13; one obsolete demo-charging test removed, 53 added: CustomerApi parsing, wallet purchase state machine, call state machine, incoming calls, session bootstrap and routing, wallet/live-call/register screens).
- `flutter build apk --debug` — PASS. Merged debug manifest has INTERNET, ACCESS_NETWORK_STATE, CAMERA, RECORD_AUDIO, MODIFY_AUDIO_SETTINGS, BLUETOOTH_CONNECT and usesCleartextTraffic; merged release manifest has no cleartext flag.
- iOS build, device/emulator run, live Razorpay Checkout and live Agora media — NOT RUN.

## Demo OTP registration routing (2026-11-13)

- Flutter format/analyzer — BLOCKED; installed VM requires macOS 14 and host is macOS 13.7.8.
- SUPERSEDED 2026-11-13 by OTP-first registration handoff: App routes new numbers to registration only after OTP verify returns a registration token. Historical check at the time remains recorded.
- Device/API flow — NOT RUN; no backend/device request was made.

## Indian phone and OTP-only Flutter screen (2026-11-13)

- Pinned Flutter 3.32.8 formatting check — PASS.
- Pinned Flutter 3.32.8 `flutter analyze` — PASS; no issues found.
- Static source check confirms 10-digit input formatting, a 6-box OTP entry row, paste distribution, backspace navigation and hidden phone/account fields after challenge request.
- Device/simulator interaction and live API validation — NOT RUN.

## Local demo OTP UI integration (2026-11-13)

- Pinned Flutter 3.32.8 formatting check — PASS; no changes required.
- Pinned Flutter 3.32.8 `flutter analyze` — PASS; no issues found.
- Existing app login displays the API `message` notice after requesting login or account-link OTP; no hard-coded client validation bypass was added.
- Live API flow and device/simulator check — NOT RUN; API runtime needs the auth schema and an eligible account.

| Date (UTC) | Command | Result |
|---|---|---|
| 2026-11-10 | `uname -m` | PASS: `x86_64` |
| 2026-11-10 | `sw_vers` | PASS: macOS 13.7.8 (22H730) |
| 2026-11-10 | `flutter --version` | BLOCKED: installed Flutter 3.44.9 fails: `Current Mac OS X version 13.0 is lower than minimum supported version 14.0` |
| 2026-11-10 | `xcodebuild -version` | BLOCKED: Xcode not installed; active developer directory is Command Line Tools |
| 2026-11-10 | `java -version` | PASS: Temurin OpenJDK 17.0.20 x86_64 |
| 2026-11-10 | `adb version` | PASS: Android Debug Bridge 1.0.41 / platform-tools 37.0.1 |
| 2026-11-10 | `sdkmanager --list_installed` | PASS: Android SDK platforms 34, 35, 36; build-tools 34.0.0, 35.0.0; cmdline tools 23.0.0 |
| 2026-11-10 | `adb devices -l` | BLOCKED: no Android emulator or device attached (ADB daemon starts successfully) |
| 2026-11-10 | Prototype asset extraction audit | PASS: logo, welcome video/poster, 8 embedded offline portraits, 15/15 story photos packaged; one unused external profile portrait URL returned 404 but is overridden by the prototype's embedded image |
| 2026-11-10 | Local asset completeness script | PASS: 27 packaged files; all 15 unique story photo IDs, 8 profile portraits, logo, poster, favicon and embedded video exist; missing list empty |
| 2026-11-10 | `check-records.sh .` | PASS: no secret-like content in continuity records |
| 2026-11-10 | `dart --version` | PASS: global Dart reports 3.12.2 stable x64; formatter startup is separately blocked by the same macOS 14 minimum runtime error |
| 2026-11-10 | `dart format .` | BLOCKED: global formatter VM reports `Current Mac OS X version 13.0 is lower than minimum supported version 14.0`; re-run with pinned SDK after download |
| 2026-11-10 | `pod --version` | BLOCKED: CocoaPods is not installed; Xcode is also unavailable, so iOS builds cannot run |
| 2026-11-10 | `emulator` / Android device check | BLOCKED: no emulator executable or attached device |
| 2026-11-10 | Official Flutter archive checksum | PASS: Flutter 3.32.8 macOS x64 SHA-256 `8bc345f85565346a02b2afa190a58bba5f1ee17aa64233f595c4e8e319efa23d` |
| 2026-11-10 | Pinned `flutter --version` / `dart --version` | PASS: Flutter 3.32.8 stable, framework `edada7c56e`, Dart 3.8.1, macOS x64 |
| 2026-11-10 | `flutter doctor -v` with pinned SDK | PASS for SDK startup, Chrome and network; Android builds work. LIMITS: Android license status remains unknown to doctor, Xcode/CocoaPods absent, Android Studio absent, no Android device/emulator; global PATH still points at incompatible Flutter 3.44.9. |
| 2026-11-10 | `flutter pub get` | PASS: 85 dependencies resolved; camera pinned to 0.11.2+1 because 0.11.1+2 does not resolve. |
| 2026-11-10 | `dart format .` with pinned SDK | PASS: 41 Dart files, no changes after final formatting. |
| 2026-11-10 | `flutter analyze` with pinned SDK | PASS: No issues found. |
| 2026-11-10 | `flutter test` with pinned SDK | PASS: 13 unit/widget tests (40 `expect` checks). |
| 2026-11-10 | `flutter test integration_test/app_journeys_test.dart -d chrome` | BLOCKED: Flutter reports `Web devices are not supported for integration tests yet`. No Android target attached. |
| 2026-11-10 | `flutter build apk --debug` | PASS: `build/app/outputs/flutter-apk/app-debug.apk` (225,168,488 bytes universal APK; Flutter reported final build success). |
| 2026-11-10 | `flutter build apk --release` | PASS: `build/app/outputs/flutter-apk/app-release.apk` (59,791,676 bytes); local release is debug-signed. |
| 2026-11-10 | `aapt dump permissions` / `badging` on release APK | PASS: application ID `com.luvzy.luvzy_app`, min API 23, target API 35; only CAMERA plus AndroidX internal non-exported receiver permission; camera hardware features optional. No microphone, storage or network-state permission. |
| 2026-11-10 | `plutil -lint ios/Runner/Info.plist` | PASS: plist syntax only; no iOS build performed. |
| 2026-11-10 | Welcome screenshot comparison, prototype vs Flutter Web, 390×844 | PASS: header, card, headline, CTA and footer geometry compared; artifacts in `artifacts/parity/`. This is responsive browser evidence, not native-device evidence. |
| 2026-11-10 | Flutter Web console during screenshot capture | PASS: zero errors; one expected `dart:developer` registration warning because web-server mode has no Dart Debug Chrome extension. |
| 2026-11-10 | Read-only reviewer | PASS: no concrete defects found; device journeys and iOS remain unverified; development APK is debug-signed. |
| 2026-11-10 | Read-only judge | NEEDS-FIX for wording only: identified “assertions” vs “tests” count terminology; corrected to 13 test declarations and 40 `expect` checks. Judge could not rerun Flutter checks in its read-only sandbox; final checks were already run in this session. |
## Notification inbox integration verification (2026-11-12)

- `dart format --output=none --set-exit-if-changed lib` — PASS.
- `flutter analyze` — PASS, no issues.
- `flutter test` — PASS, 13 tests.
- `flutter build apk --debug` — PASS, built `build/app/outputs/flutter-apk/app-debug.apk` with compileSdk 36.
- No Android device/emulator is attached, so native auth/inbox interaction was not exercised. Live backend integration was not run; port 8002 was not accessed.
- API host defaults to Android emulator `10.0.2.2:8002`; configure `--dart-define=LUVZY_API_BASE_URL=https://<api-host>` for physical devices and release. Deployment-side migrations/scheduler/queue remain required.
- No separate level-3 tester/judge session available. Repo has no Git metadata; scope cannot be diff-verified.

## Backend-driven auth validation (2026-11-13)

- `dart format lib/core/network/customer_api.dart lib/features/auth/presentation/screens/auth_screens.dart` — PASS; no changes after formatting.
- Pinned Flutter 3.32.8 `flutter analyze` — PASS; no issues found.
- Source inspection — PASS; auth screens use no client `validator:` functions, parse Laravel `errors` into field maps, and render the returned messages inline.
- App OTP endpoint runtime validation — INCONCLUSIVE; isolated request hit Laravel throttle middleware before FormRequest validation. No SMS was sent, no database migration was applied, and port 8002 was not accessed.
- Automated tests, device/simulator flow and independent Level-3 tester/judge — NOT RUN / unavailable.
- Git diff/scope — UNAVAILABLE; checkout has no Git metadata.

## Phone-only registration and city select (2026-11-13)

- Pinned Flutter 3.32.8 `dart format --output=none --set-exit-if-changed lib/core/network/customer_api.dart lib/features/auth/presentation/screens/auth_screens.dart` — PASS; no changes needed after formatting.
- Pinned Flutter 3.32.8 `flutter analyze lib/core/network/customer_api.dart lib/features/auth/presentation/screens/auth_screens.dart` — PASS; no issues found.
- Full device/API flow and DB access — NOT RUN. Automated tests — NOT RUN (not requested). Independent Level-3 review/security/tester/judge — unavailable. Git metadata absent.

## OTP-first registration handoff correction (2026-11-13)

- Pinned Flutter 3.32.8 Dart format check — PASS.
- Pinned Flutter 3.32.8 `flutter analyze lib/core/network/customer_api.dart lib/features/auth/presentation/screens/auth_screens.dart lib/app/router/app_router.dart` — PASS; no issues.
- Static source review — PASS; App registration route requires login verification handoff and renders no OTP/email/DOB/password field.
- Device/API/DB flow — NOT RUN. Automated tests not run (not requested). Independent Level-3 checks unavailable. Git metadata absent.
