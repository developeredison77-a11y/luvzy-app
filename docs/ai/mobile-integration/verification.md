# Verification log — mobile integration

## 2026-12-06 Functional fixes, UI and website parity

| Check | Result |
|---|---|
| `dart format --set-exit-if-changed lib test` | PASS, 694 files, 0 changed |
| `flutter analyze` | PASS, no issues |
| `flutter test` (full) | PASS, 825 tests, two consecutive lead runs; independent tester 820 x2 before the last fixes; judge run 821/1 (timing flake in `safety_screens_test.dart`, then 5/5 isolated passes and the wait fixed) |
| Adversarial widget tests | Sticky pill hidden on full-screen routes and with the keyboard open; boy deep link `/earnings/withdraw` redirects to `/home` with no `/host` request; rapid hero+banner taps give one `/calls/config`; 40-character name at text x2 and 320 px has no overflow; story viewer has no Pause and no overflow at 360x800 text x1 and x2; release build never binds sideload billing; coin pack reads "100 + 10 bonus coins" |
| Backend `--filter 'MobileApiRoutesTest\|HostEarningsApiTest'` | OK, 25 tests (non-host earnings, withdrawal, payout-account POST, plan selection PUT refused; no payout rows written) |
| Backend payments/OTP/earnings filters (judge) | OK, 332 tests, 38 MySQL-only skips |
| Backend full suite (tester) | 1553 tests, 1 failure: known Defender temp-file case `QaStoriesVisibilityTest` (php-as-jpg), 61 skipped |
| Device / emulator runtime | NOT RUN: no USB device; emulator cannot start (no hypervisor driver) |
| LAN Test Mode smoke (curl/python to `192.168.1.102:8030`, scratch SQLite) | Demo OTP login 200; `GET /wallet/packages` 3 packs; `POST /wallet/orders` with client `amount`/`coins` refused 422 (prohibited); without them 201, server price `amount_minor` 2000 INR, checkout key `rzp_test_…`, Razorpay test order id. Payment completion in the sheet not run (needs the phone). |
| `flutter build apk --debug --split-per-abi` (app `main` 2cbce9b) | PASS: arm64-v8a 186.0 MB, armeabi-v7a 149.2 MB, x86 152.6 MB, x86_64 153.0 MB; bundled `.env` has the LAN API/Reverb, `LUVZY_RAZORPAY_CHECKOUT=true`, `LUVZY_SIDELOAD_TEST_BILLING=true` (debug only). Phone stack runs with `RAZORPAY_ENABLED=true RAZORPAY_MODE=test RAZORPAY_SIDELOAD_TEST_CHECKOUT=true` plus `schedule:work` for reconcile. |

## 2026-12-02 LAN phone-test build

| Check | Result |
|---|---|
| LAN backend for real phones | Synthetic scratch SQLite DB only (never `luvzy_db`; backup taken first). API `http://192.168.1.103:8030`, Reverb `ws://192.168.1.103:8082`, queue worker, launched by a session-scratch script with a guard that refuses any other DB. `APP_URL=http://luvzy-phone.test` because the backend allows the demo OTP only on dev hosts; the app re-roots `/api/` URLs onto its own host. The earlier zrok public tunnel and webhook gateway from the Razorpay round were stopped. |
| LAN smoke test (curl from this PC to the Wi-Fi IP) | Boy `+918000000006` and girl `+917000000003`: demo OTP request 202, verify returns a token, `auth/me`, `home`, `home/stories`, `wallet`, `chat/unread-count` 200, logout 200. |
| `flutter build apk --debug --split-per-abi` with the LAN `.env` | PASS: arm64-v8a 170,951,708 bytes, armeabi-v7a 132,428,132 bytes (plus x86 and x86_64); bundled `.env` points at the LAN API and Reverb; checkout lock false. Debug manifest allows cleartext. |
| Install and run on a real phone | Pending the owner's devices. |

## 2026-12-02 Android debug build (Windows)

| Check | Result |
|---|---|
| `flutter build apk --debug` with `JAVA_HOME=C:\Users\user\sdk\jdk-17.0.21.1+2` and `ANDROID_HOME=C:\Users\user\sdk\android` (both installed earlier, not on PATH) | PASS: `build\app\outputs\flutter-apk\app-debug.apk`, 480,880,066 bytes, SHA-1 `acb6a8009c5602a227ecd82f02941a88fa255b03`, Gradle 343.9 s. First Android compile after the Z plugin-set change. |
| `aapt dump badging` | package `com.luvzy.luvzy_app` (placeholder ID), versionCode 1 / 1.0.0, minSdk 23, targetSdk 35; camera, microphone, foreground-service and phone-state permissions still declared (from Agora and permission_handler). |
| Bundled `.env` | Local copy of `.env.example`: placeholder API base `http://10.0.2.2:8002` (Android emulator host only), Reverb empty (polling fallback), `LUVZY_RAZORPAY_CHECKOUT=false`; no secrets. |
| Release APK | BLOCKED by design (EXT-2): `android/app/build.gradle.kts` requires `android/key.properties` (owner keystore) and an owner-approved `LUVZY_ANDROID_APPLICATION_ID`; `tool/build_android_release.sh` also requires an https `.env`. |
| Install/run on device or emulator | NOT RUN: no device attached and no emulator image. |

## 2026-12-02 MOB-014 test-gap closure

| Check | Result |
|---|---|
| Wallet/earnings tester: format, analyze, `flutter test --no-pub test/modules/wallet test/modules/earnings` x3 | 0 changed; no issues; 76/76 each run (66 new: purchase verify, 202 polling with the 2 s interval, pending after 10 polls, verify network loss, 422 signature mismatch, cancel, idempotency-key drops, replayed orders, empty checkout key, 403 platform_disabled and other reasons, alternative billing token and refusals, double-start guard; earnings formatting, 403 non-host, paging, pages, blocked withdrawals, payout field errors). Checkout enabled only through test-local constructors. |
| Chat/discovery tester: format, analyze, `flutter test --no-pub test/modules/chat test/modules/discovery` x3 | 0 changed; no issues; 39/39 each run (22 new: 4 s polling only while active, pause/resume catch-up, contact-details rejection keeps the draft, chat list render/search/unread/empty/error, thread receipts/low-message warning/purchase prompt/top-up/error retry, explore filters, discover like, member profile detail and 404). |
| Lead: `dart format --set-exit-if-changed lib test integration_test`; `flutter analyze --no-pub`; full `flutter test --no-pub` | 664 files 0 changed; No issues found; 713/713 PASS. |
| Product defects found by the new tests | None. Intended behaviour changes asserted: chart day label `Nov 14`, compact axis `1.5K`, IFSC uppercasing in the use case, chat thread reports coin spend as activity instead of reloading the wallet itself. |
| Not covered | Real Razorpay Checkout / Play Billing, profile-page call buttons through `ActiveCallBloc`, mark-read after a polled message, extension purchase success at bloc level. |

## 2026-12-02 Cutover Z fixes (lead, after judge NEEDS-FIX)

| Check | Result |
|---|---|
| Release `.env` guard on scratch copies (`LUVZY_CHECK_ENV_ONLY=1`) | duplicate `LUVZY_API_BASE_URL` (http then https) rc=1 naming the key only; valid CRLF rc=0; `REVERB_SCHEME=http` with host rc=1; empty host rc=0; missing file rc=1. Judge separately ran 9 cases, all as specified. |
| `support_test.dart` "polls while live updates are down" alone | 5/5 PASS after replacing fixed sleeps. |
| `flutter analyze --no-pub` | No issues found. |
| Full `flutter test --no-pub --reporter compact`, 3 consecutive runs, nothing else running | 625/625, 625/625, 625/625. |
| Old-to-new test map | `test-map.md`: 266 old tests: 188 mapped, 29 partial, 5 dropped, 44 gaps (MOB-014). Same-name rows matched by name, not re-read body by body. |
| Judge (Claude, read-only, re-ran checks) | NEEDS-FIX: adapter file-lock flake, inaccurate Z test rows, missing test map. All three addressed above; gaps tracked as MOB-014. |

## 2026-12-02 Cutover Z

| Check | Result |
|---|---|
| Blocker grep over `lib test integration_test pubspec.yaml` | Only the storage key string `luvzy_customer_api_token` remains (intentional); no imports of deleted code |
| `flutter pub get --offline` after dependency removal | OK; lock dropped 16 packages (camera x5, shared_preferences x7, riverpod, flutter_riverpod, state_notifier, stream_transform), sdks range relaxed to `>=3.8.0` / `>=3.32.0`; `pub get --enforce-lockfile --offline` then OK |
| `flutter analyze --no-pub` | No issues found |
| `dart format --output=none --set-exit-if-changed lib test integration_test` | 654 files, 0 changed |
| `flutter test --no-pub` (full) | Implementer: 625 pass in 2 runs, 1 run 624/1 (not identified). Independent tester: 1 of 3 runs failed `support_test.dart` "polls while live updates are down" (fixed 60 ms wait). Judge: 2 of 3 runs failed with Windows `PathAccessException` (errno 32) in profile upload tests: `FakeHttpAdapter` never read multipart request streams, keeping the upload file open. Fixes: support test waits on observed polls; the adapter drains multipart streams; the create-story page test advances the fake clock while the upload reads the file. Lead after fixes: analyze No issues; full suite 625/625 in consecutive runs (see the cutover-fix row). |
| `bash tool/check_rules.sh` (whole lib) | all rules pass |
| `build_android_release.sh` env check | `bash -n` OK; 8 scratch `.env` cases behave as specified (missing, http base, no base, REVERB_SCHEME missing or http with host set, https OK, empty host OK, quoted/CRLF OK) |
| `flutter build apk --debug` | NOT RUN to completion: `ERROR: JAVA_HOME is not set and no 'java' command could be found in your PATH.` (no Android SDK on this machine) |
| Device, live API, Reverb, Agora | NOT RUN |

## 2026-12-02 Windows continuation — Stories, Home, Shell, Settings, journeys

All runs on Windows with pinned Flutter 3.32.8 (`C:\Users\user\sdk\flutter-3.32.8\bin`), packages from the lockfile, local `.env` copied from `.env.example`.

| Check | Result |
|---|---|
| Baseline at f0a89ae: `flutter analyze --no-pub` / full `flutter test --no-pub` | 1 known `assets/video/` warning / 727 pass, 3 known old failures (screens_test registration, discovery_test likes favorites_only, safety_test blocked paging). |
| Lead pre-dispatch (WatchPresence, AppText getters): analyze + `test/modules/profile test/core` | Only the known warning; 105/105 PASS. |
| S writer: format, analyze, `flutter test --no-pub test/modules/stories`, `check_rules.sh lib/modules/stories` | 0 changed; no issues; 95/95 PASS (4 repeats); rules PASS. Image stories only; video playback untested. |
| H writer: format, analyze, `test/modules/home test/modules/shell test/modules/wallet test/core test/modules/auth/auth_app_flow_test.dart test/modules/profile`, rules | 0 changed; no issues; 160/160 PASS; rules PASS. |
| T writer: format, analyze, `test/modules/settings test/modules/auth`, rules | 0 changed; no issues; 119/119 PASS; rules PASS. |
| Lead integrated full run after S/H/T | analyzer only known warning; 889 pass / 3 known old failures. |
| T2 + H4 writer: analyze whole project; `test/journeys test/modules/{profile,shell,home,settings,auth} test/core` | No issues (an empty untracked `assets/video/` dir now exists locally, which hides the warning until Z removes the declaration); 273/273 PASS. One earlier identical run had 2 Windows temp-dir teardown errors (`PathAccessException`, errno 32) in profile repository tests. |
| Independent tester after review fixes: format, analyze, `test/modules/shell test/modules/stories`, full suite | 0 changed; no issues; 121/121 PASS; full 898 pass / 4 fail = 3 known old + old Riverpod `test/chat_test.dart` "keeps polling on the interval until paused" (timing flake, fails 2 of 3 isolated runs; file is deleted at Z). Each new regression test failed with its fix reverted and passed on restore (checksums matched). |
| Reviewer (Claude, read-only) | PASS; 1 medium + 2 low, all fixed (see current-task). |
| Security (Claude, read-only) | PASS; no findings. |
| Second opinion (non-Claude) | BLOCKED: review script crashed (cp1252 decode; then Codex CLI not installed, no OpenCode fallback). |
| Device, live API, Reverb, Agora, `integration_test` on device | NOT RUN: no Android device/emulator, no isolated Agora project. |

## 2026-12-02 transfer verification

| Check | Result |
|---|---|
| Pinned Flutter 3.32.8 `flutter analyze --no-pub lib/modules/stories lib/modules/wallet lib/modules/earnings lib/modules/host_plans lib/modules/spotlight lib/core/text/app_text.dart` | PASS, no issues, after the Stories preliminary page edits and W2c wallet race fix. Static analysis only. |
| Pinned Flutter 3.32.8 `flutter test --no-pub test/modules/wallet test/modules/earnings test/modules/host_plans test/modules/spotlight test/modules/stories --reporter expanded` | PASS 18/18 after W2b preliminary pages and W2c final test additions. Log `/tmp/luvzy-handoff-w2-test.log` (local, not committed). This does not cover Stories pages, live wallet APIs or devices. |
| Pinned Flutter 3.32.8 `flutter test --no-pub test/modules/profile test/modules/discovery test/modules/chat --reporter compact` | PASS 45/45; focused W2a modules only. |
| Backend `php artisan test tests/Feature/WebsiteHomeApiTest.php --compact` | PASS 17/17, 193 assertions; website and mobile alias following state. In-memory SQLite, not production MySQL. |
| Combined Flutter Wave 2 focused suites | 63/63 across the two lead runs; distinct scopes, not full app suite. |
| Device/live API/Agora/production readiness | NOT TESTED/BLOCKED: no attached Android device or isolated Agora staging project; no live backend integration in this transfer. |

## 2026-12-02 continuation

| Check | Result |
|---|---|
| Backend profile follow-state fix, `php artisan test tests/Feature/WebsiteHomeApiTest.php --compact` | PASS: 17 tests, 193 assertions, in-memory SQLite. Includes viewer-scoped `following` false for reverse follow and true for owned follow on both website and mobile API aliases; existing unauthorized/eligibility checks remain covered. |
| `vendor/bin/pint --test app/Http/Controllers/Api/Website/Home/HomeController.php tests/Feature/WebsiteHomeApiTest.php` | PASS. |
| Android device discovery | `adb devices -l` previously empty; device runtime remains BLOCKED, not inferred from source or widget tests. |
| Lead rerun `flutter test --no-pub test/modules/profile test/modules/discovery test/modules/chat --reporter compact` (pinned 3.32.8) | PASS: 45/45. Focused module/repository/Bloc tests only; not live backend, browser, or device verification. Existing `assets/video/` warning persists. |
| Lead rerun `flutter analyze --no-pub lib/modules/profile lib/modules/discovery lib/modules/chat` | PASS: no issues. |

## 2026-12-02 Codex Wave 2 recovery

| Check | Result |
|---|---|
| Git status/branches/worktrees in backend, website and app | App `feature/mobile-bloc-migration` at `544fe07`, 73 dirty entries, none staged; backend `main` at `e828a74`, 14 dirty entries, none staged; website `main` at `6def081`, clean. One worktree per repo. Source edits preserved. |
| W2a `~/development/flutter-3.32.8/flutter/bin/flutter analyze lib/modules/profile lib/modules/discovery lib/modules/chat` | PASS, no issues (read-only specialist run). This is static analysis only. |
| W2c `~/development/flutter-3.32.8/flutter/bin/flutter analyze lib/modules/wallet lib/modules/earnings lib/modules/host_plans lib/modules/spotlight` | FAIL, 158 analyzer issues. Decisive examples: undefined `GetEarningsOverview` in `earnings_bloc.dart:25`; missing generated English `hostPlansTitle` and wallet order status getters. No source fix yet. |
| W2a/W2b/W2c runtime and migrated tests | NOT TESTED. Profile has three module test files; Discovery, Chat, Stories and W2c module tests are absent. Stories module remains a no-route stub. No Android device/browser/API verification. |
| `~/development/flutter-3.32.8/flutter/bin/flutter test test/modules/profile` | FAIL: 24 passed, 4 failed. Output included request-count mismatches at `my_profile_bloc_test.dart:144` and `:166` (sign-out expected one request, observed zero); the full test output was truncated and needs a captured focused rerun before correction. Legacy `assets/video/` pubspec warning appeared. This does not undo the scoped analyzer PASS. |
| `~/development/flutter-3.32.8/flutter/bin/flutter test test/modules/profile --reporter expanded` | FAIL: 25 passed, 3 failed. Captured `/tmp/luvzy-w2a-profile-test.log`: presence revert at `my_profile_bloc_test.dart:90`, realtime reload at `:119`, incoming-ring reload request count at `:144`. The first run failed four cases including sign-out; varying failures require root-cause investigation rather than treating the suite as verified. |
| `adb devices -l` | BLOCKED: no attached Android device or emulator. |
| Profile focused isolated reproduction (`flutter test --no-pub test/modules/profile/my_profile_bloc_test.dart --plain-name 'presence toggles optimistically and reverts when refused' --reporter expanded`) | FAIL: 0 passed/1 failed. `presenceBusy` was still true at assertion `my_profile_bloc_test.dart:90`; read-only debugger traced the test to a fixed 30 ms wait before asynchronous Dio/Bloc completion. No product defect confirmed. |
| `~/development/flutter-3.32.8/flutter/bin/flutter analyze --no-pub lib/modules/stories` | FAIL: 3 issues. Missing `storiesStatusRemoved`/`storiesStatusHidden` accessors in `story_labels.dart:31-32`; unsupported `errorFallback` named parameter in `story_media_view.dart:41`. Captured `/tmp/luvzy-w2b-stories-analyze.log`. |
| W2c analyzer diagnostic rerun (`flutter analyze --no-pub lib/modules/wallet lib/modules/earnings lib/modules/host_plans lib/modules/spotlight`) | FAIL: 158 issues (157 errors). Errors by module: Spotlight 90, Host Plans 52, Wallet 13, Earnings 2. All 155 non-Earnings errors reference missing generated `AppLocalizations` members; Earnings has two undefined `GetEarningsOverview` class references. Captured `/tmp/luvzy-w2c-analyze.log`. No code changed. |
| Localization-source backup before removal | PASS: private 0600 archive `~/.luvzy/backups/mobile-english-cutover-20261202T023649Z/localization-source.tgz`, 175 entries, SHA-256 `f0989d64d58a9e21c984224984e0da6bb58749dae571607d15c4606706a20910`. Tar list has no `.env`, signing key or credential file. |
| Backend mobile API regression, `php artisan test tests/Feature/MobileApi tests/Unit/ApiRoutesTest.php --compact` | PASS: 21 tests / 761 assertions on in-memory SQLite (`phpunit.xml` sets `DB_CONNECTION=sqlite`, `DB_DATABASE=:memory:`). Covers shared route parity, auth/verification gates, privacy, rate limits, object-level call authorization, OpenAPI drift and logout toast. Backend mobile API files remain uncommitted and preserved. |
| English-only cutover, independent lead `flutter test --no-pub test/core/localization test/modules/profile --reporter expanded` | PASS: 34/34. English copy tests cover typed interpolation and seven plural methods at 0/1/2; Profile tests include observable presence/realtime/call/logout completion. Captured `/tmp/luvzy-cutover-lead-tests.log`. |
| English-only cutover, lead `git diff --check` and `bash tool/check_rules.sh lib/modules lib/shared lib/app.dart` | PASS. Rules reject Riverpod/provider/http, direct Dio, SnackBar, fake/demo code in lib and hardcoded UI text. Targeted runtime search found no `AppLocalizations`, `AppLanguage`, `context.l10n`, language storage key or `/settings/language` in migrated `lib`. App-wide analyzer remains blocked by W2 gaps. |
| Recovery source archive before W2 edits | PASS: private 0600 `~/.luvzy/backups/mobile-w2-recovery-20261202T030238Z/source.tgz`, SHA-256 `f45c1c9dfcdcfb52c248a0c70df32648f64b8828aab8aef8842f2519da0bbfb6`. Named source/tests/tools/fonts only; tar list excludes `.env` and signing files. |

All backend tests: phpunit in-memory SQLite (`phpunit.xml`), no `bootstrap/cache/config.php`. No configured DB touched.

## 2026-12-01 Batch 0 — mobile API surface
| Check | Result |
|---|---|
| `route:list --path=api --json -v` before vs after (121 website routes: method, uri, name, action, middleware) | 0 differences |
| Mobile routes with identical (action, middleware) website twin | 109 / 109 |
| `php artisan test tests/Feature/MobileApi tests/Unit/ApiRoutesTest.php` | 19 passed, 533 assertions |
| Pint `--test` on changed backend files | clean (after Pint on BroadcastMemberPageUpdates) |
| Full backend `php artisan test --compact` | 1470 passed, 60 skipped (MySQL-only), 0 failed, 25280 assertions, 323.7s — includes unrelated in-flight financial work |
| OpenAPI spec | 94 paths / 109 operations, unique operationIds, parses with symfony/yaml; drift test passes. External OpenAPI linter not run (unrequested npx download declined) |
| Flutter 3.32.8 `dart format` | clean |
| `flutter analyze` | 1 pre-existing warning: `assets/video/` declared in pubspec but folder removed in commit 7a13b75 |
| `flutter test` | 277 passed |

Not verified: device/emulator run, live backend traffic from the app.

## 2026-12-01 Batch 0 independent review
- reviewer (opus, read-only): PASS, no Critical/High/Medium. Lows fixed: mobile logout toast parity (ApiActionToast maps `api/v1/app/auth/logout` too), dead `ApiRoutes::isMobile` removed, object-level authz test now uses a real call between two other members (intruder gets 404 on show/end/token, status unchanged), OpenAPI drift test now also checks `x-route-name` and public/secured per operation. Media URL contract documented in the spec (opaque, may point at shared `/api/v1` media routes).
- security (opus, read-only): PASS, no Critical/High/Medium. Router probes: traversal/case/encoding variants 404 or fall to encoding-proof name checks; limiter keys path-independent; CORS `api/*`, Sanctum stateful behaviour identical; webhooks absent from mobile; docs not web-served. Low (pre-existing, also /api/v1): `host/earnings%2Foverview` skipped explicit no-store → fixed with `ApiRoutes::isHostFinancial` (route-name first, decoded-path fallback) in middleware and exception responder; regression test covers both surfaces.
- After fixes: `tests/Feature/MobileApi` + `tests/Unit/ApiRoutesTest.php` 21 passed / 761 assertions; with HostEarningsApiTest 31 passed; Pint clean.
- Open (reviewer risk note, pre-existing): with `route:cache`, unnamed routes get `generated::` names, which affects default toast titles on both surfaces. Verify once in a disposable checkout before production.

## 2026-12-01 F0 foundation (lead re-run)
| Check | Result |
|---|---|
| `flutter analyze` | 1 issue: known `assets/video/` warning |
| `dart run tool/l10n/check_arb.dart` | OK — 776 keys × 6 languages |
| `bash tool/check_rules.sh` on new dirs | all rules pass |
| `flutter test` | 366 passed, 3 failed (old Riverpod tests left half-edited by stopped Batch A: screens registration, discovery likes favorites_only, safety blocked paging) |
| Token key / storage options | `luvzy_customer_api_token`, default `FlutterSecureStorage()` — unchanged |
| `flutter build apk --debug` | built (agent-reported; not re-run by lead) |

## 2026-12-02 Wave 1 (lead re-run after W1a/W1b/W1c)
| Check | Result |
|---|---|
| `dart format --set-exit-if-changed` (lib/modules, lib/shared, core api/realtime, test/modules, fakes, core) | 299 files, 0 changed |
| `flutter analyze` | 1 issue: known `assets/video/` warning |
| merge_arb + gen-l10n + check_arb | OK — 897 keys × 6 languages |
| `tool/check_rules.sh` on new dirs | all rules pass |
| Stray probe/debug test files | none |
| `flutter test` (full) | 679 passed, 3 failed (known old: screens_test registration, discovery_test likes favorites_only, safety_test blocked paging) |
Not verified: device/emulator behaviour of auth gate, calls, realtime.
