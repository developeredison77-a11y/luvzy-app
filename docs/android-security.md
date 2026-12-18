# Android security notes

## Screenshots and screen recording (FLAG_SECURE)

Screenshots, screen recording and the Recents thumbnail are blocked in every build type (debug, profile,
release). There is no override and no debuggable exception.

- `LuvzyApplication` (set as `android:name` in the manifest) registers activity lifecycle callbacks that add
  `FLAG_SECURE` to EVERY activity of the process: `onActivityPreCreated` (API 29+, before the first frame),
  then `onActivityCreated`, `onActivityStarted` and `onActivityResumed` to re-assert. This covers SDK and plugin
  activities (Razorpay checkout, image picker, crop, webview, permission helper) as well as `MainActivity`.
- `MainActivity` also applies it in `onCreate` and `onResume` (defence in depth, window recreation).
- On Android 13+ each activity also calls `setRecentsScreenshotEnabled(false)`.
- Video surfaces (Agora `AgoraVideoView`, SurfaceView-based platform view) sit inside the secure window and
  inherit its protection. `agora_rtc_engine` 6.6.4 offers `useFlutterTexture`, but the rendering mode was not
  changed because the window flag already covers it.
- Audio: `android:allowAudioPlaybackCapture="false"` stops screen recorders and other apps from capturing the
  app's playback sound (Android 10+). Call audio is voice-communication audio, which Android never lets other
  apps capture. A recorder using the microphone still hears the room, which no app can prevent.
- Verified on a Samsung SM-M055F (2026-12-11): `adb screencap` and `screenrecord` of LUVZY are black.
- QA screenshots are no longer possible on device (the old system-property override was
  removed). Capture UI evidence from an emulator or with another approach that does not need a device screenshot.

Logic and tests: `ScreenCapturePolicy.kt`, `LuvzyApplication.kt`, `ScreenCapturePolicyTest.kt`.

Residuals:

- Notifications and other system UI are outside the app window; `FLAG_SECURE` cannot cover them.
- iOS is not built; it would need a separate approach.
- Websites opened in a browser cannot block screenshots.

## Ongoing calls in the background and Picture-in-Picture

A live call survives the app leaving the screen. Native pieces: `CallForegroundService.kt`, `CallPip.kt`,
`PipPolicy.kt`, `CallUiState.kt`, `CallUiChannel.kt`, `CallControlReceiver.kt`, `MainActivity.kt`.
Dart reports the call state over `luvzy/call_ui`; native sends button presses back over
`luvzy/call_ui/actions` and PiP transitions over `luvzy/call_ui/pip`.

- Foreground service: `CallForegroundService` declares `microphone|camera` types only (no `phoneCall`). It starts
  when an outgoing call starts ringing (or the channel join begins) and stops on every end path. A second start
  with the same media type only refreshes the notification. Android 14+ can refuse a start from the background;
  the call then continues in the foreground only.
- Notification: `NotificationCompat.CallStyle.forOngoingCall` with the peer name, a chronometer once the call is
  live, End and Mute/Unmute actions, and a private lock-screen version ("LUVZY call in progress"). If the OS rejects
  CallStyle the service falls back to a plain notification with the same actions. Channel `luvzy_call`, id 4101.
  All PendingIntents are explicit and `FLAG_IMMUTABLE`; `CallControlReceiver` is not exported and accepts only the
  five known action strings. A hang-up with no Dart listener stops the service.
- Picture-in-Picture: system PiP on `MainActivity` (`supportsPictureInPicture`), for audio and video calls.
  Video is 9:16, audio 1:1. Buttons: mic, camera (video only), end; the list respects
  `getMaxNumPictureInPictureActions` and always keeps End. Auto-enter on API 31+, `onUserLeaveHint` on API 26-30.
  Entering is allowed only while a call is ringing (outgoing) or live and Dart says the call screen is current
  (no wallet or gift sheet open). PiP unsupported, disabled in system settings, or refused by the system never
  crashes: the Minimize button falls back to moving the task to the background.
- `SYSTEM_ALERT_WINDOW` is not used and not requested.
- `FLAG_SECURE`: unchanged. `ScreenCapturePolicy` still applies to the whole window, so the PiP window is also
  hidden from screenshots, recordings and non-secure displays. The notification is outside the app window.
- Incoming calls while in PiP: `AppVisibility.resumed` is false in PiP, so `LuvzyMessagingService` rings natively.
- Dismissal rule: closing the PiP window (X or swipe) keeps the call running with its notification
  (`PipPolicy.END_CALL_ON_DISMISS = false`). Swiping the app from Recents: the service is declared `stopWithTask="false"` (with `true` the system never
  calls `onTaskRemoved`). `onTaskRemoved` dispatches hang-up to Dart; if Dart is not listening the service stops
  at once, otherwise a native safety stop fires after 7 s. When the Flutter engine is already gone the server call
  is not hung up from the client: the server heartbeat timeout ends it (backstop).
- Video calls: dismissing the PiP window, or minimizing to the background without PiP, turns the camera off
  (privacy: no self-view, no camera indicator before Android 12); only the member turns it back on (screen, PiP or
  the notification Camera button). Unmute and Camera on in the notification need the device unlocked (API 31+).
  Every action button has its own PendingIntent request code.
- Tests: `PipPolicyTest.kt`, `PipExitResolverTest.kt`, `CallUiSnapshotTest.kt`.

Google Play checklist:

- Play Console foreground service declaration for microphone and camera: "User-initiated audio and video calls
  continue while the app is minimized". Attach a short video of the notification and the PiP window.
- Do not declare the `phoneCall` type (it needs `MANAGE_OWN_CALLS` and a self-managed ConnectionService).
- Keep the `USE_FULL_SCREEN_INTENT` declaration and the `POST_NOTIFICATIONS` prompt for incoming calls.
- Data safety form: camera and microphone use disclosed.

## Backup, cleartext, logging, obfuscation

- `allowBackup=false`, plus `data_extraction_rules.xml` (Android 12+) excluding everything from cloud backup and
  device transfer (C-04).
- `network_security_config.xml` forbids cleartext in release. The debug source set overrides it for local
  development (C-06). `ReverbClient` never opens `ws://` when `kReleaseMode`.
- `main.dart` turns `debugPrint` into a no-op in release (C-08).
- `tool/build_android_release.sh` builds with `--obfuscate --split-debug-info=build/symbols` (C-07). Archive
  `build/symbols` privately; it decodes crash stack traces. Never ship it.
- Release build: `tool/build_android_release.sh [aab|apk|both]` (default `both`). Play needs the app bundle
  (`build/app/outputs/bundle/release/app-release.aab`); the split-per-ABI APKs are for direct distribution. The
  script aborts on a missing/non-https API URL, either Razorpay flag set to true, and any `.env` key that
  `app_env.dart` does not read (`.env` ships inside the app). Needs `android/key.properties` and
  `LUVZY_ANDROID_APPLICATION_ID`.
- Release startup: `main()` throws if the API base URL is not https or points at localhost/127.0.0.1/10.0.2.2, and
  `AppEnv` ignores both Razorpay flags under `kReleaseMode`.
- `targetSdk = 36` (Play requirement). The release source set (`src/release/AndroidManifest.xml`) removes the
  NFC permission and Razorpay's exported `DeeplinkActivity`; debug keeps them for sideload Test Mode. The main
  manifest removes Agora's unused screen-sharing service/activity/permission and `READ_PHONE_STATE`, and caps the
  legacy `BLUETOOTH` permission at API 30. `com.razorpay:checkout` is pinned to 1.6.41 in `build.gradle.kts`.

## Location

- The app does not declare or request any location permission. The sign-up City field starts as "Kochi" and
  the member can edit it (owner decision 2026-12-13). Play Console Data safety: no location data.

## Open items (not code changes)

- C-12: restrict the Firebase Android API key to the release package and SHA-256 and to the Firebase
  Installations / FCM Registration APIs in Google Cloud; use a separate Firebase project for production.
- C-13: always set `VITE_ANDROID_APP_PACKAGE` in production website builds, or move to verified https App Links.
- C-14: while the keyguard is locked the app can show over the lock screen for a call launch. Dart does not
  report which route is on top, so shell routes are not hidden. Needs a device run before changing call UX.
