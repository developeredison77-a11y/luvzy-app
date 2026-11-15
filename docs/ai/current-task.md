# Current task

## OTP-first registration handoff and city select (2026-11-13)

- **Goal:** Verify the phone on the login flow, then show new numbers a profile-only registration form.
- **Status:** Implemented. Login routes verified new numbers to registration with phone, challenge and backend-issued 10-digit + 16-character registration token. Registration screen has no OTP, email, DOB or password input; App city selector and profile-type segmented toggle remain.
- **Verification:** Pinned Flutter 3.32.8 format and analyze pass with no issues. No device/API/DB flow. Independent Level-3 checks unavailable; no Git metadata.
- **Next action:** Apply backend migrations in a confirmed environment and verify on an isolated database/device.

## Demo OTP sign-in and registration routing (2026-11-13; superseded behavior)

- **Historical behavior:** App routed to registration as soon as the backend reported an unlinked number.
- **Superseded by:** OTP-first handoff above. New numbers enter registration only after OTP verification and a short-lived registration token.

## Indian mobile and focused OTP step (2026-11-13)

- **Task ID:** 2026-11-13-luvzy-indian-phone-otp-ui
- **Goal:** Restrict auth phone entry to 10 Indian mobile digits and show only a six-box OTP step after API acceptance.
- **Status:** implemented; Dart formatting and Flutter analysis pass. No device/simulator flow was run.
- **Next action:** exercise paste, backspace and verify on a simulator/device against an isolated API account.

## Local demo OTP support (2026-11-13)

- **Task ID:** 2026-11-13-luvzy-demo-otp
- **Goal:** Let local app login and account-link flows use the backend-issued demo OTP without SMS.
- **Status:** implemented; Flutter formatting and analysis pass. The app displays the demo instructions returned by the API.
- **Next action:** exercise the request/verify flow on a simulator/device when an isolated migrated backend is available.

## Backend-driven auth validation (2026-11-13)

- **Task ID:** 2026-11-13-luvzy-api-validation
- **Goal:** Replace client auth validators with Laravel field messages and use the app-specific phone OTP API.
- **Risk level:** 3 — authentication and API contract.
- **Status:** implementation complete; `CustomerApi` parses Laravel field errors, OTP/link/register use app endpoints, and analysis passes. Live app endpoint validation remains unverified because the isolated request was throttled before FormRequest handling.
- **Acceptance:** [x] app auth APIs have field-validation FormRequests; [x] Flutter displays returned field errors inline; [x] OTP login and existing-account linking use secure token storage; [x] Flutter analysis passes; [ ] app endpoint runtime validation and simulator/device flow.
- **Next action:** verify against the intended backend after SMS/schema setup; do not access port 8002 or an unconfirmed database for this check.

---

## Recovery checkpoint (2026-11-12)

- Taken over by Codex after interruption. Source inspection confirms implementation files exist; previous verification is treated as stale until rerun. All three projects lack Git metadata, so change scope cannot be proven with Git.
- Do not use configured DB or port 8002. Continue with isolated test database and local static/build checks.

## Real in-app notification inbox integration (2026-11-12)

- Owner: Codex. Risk: Level 3 (customer authentication and notification recipient data).
- User explicitly authorized integration for both the Flutter app and React website. Keep the rest of the prototype workflows local; use backend auth only to establish a real inbox identity.
- Planned: Laravel Sanctum bearer-token login/register, securely store Flutter token with platform secure storage, fetch/paginate inbox and unread count, mark single/all read, sync notification preference. Preserve demo data as demo and never store tokens in SharedPreferences.
- Implemented: email/password registration and login use Laravel Sanctum; mobile bearer token uses OS secure storage, inbox/read actions and notification preference use the API, and unread header badge uses real API metadata. Removed simulated OTP route. Other app workflows remain local.
- Auth flow subsequently changed by user request on 2026-11-13: Flutter login/register now use the app OTP API; local/testing OTP issuance is handled by the current demo OTP task above.
- Status: implementation, analysis, tests, and Android debug build complete; live-device/customer API journey remains unverified. Independent level-3 tester/judge gate unavailable.
- Next: exercise login, opt-in, inbox, and logout on a connected Android device against an allowed reachable HTTPS backend. No device/backend runtime was available in this session.

- Task: LUVZY prototype v23 Flutter implementation
- Goal: Build a local/static Android and iOS Flutter app in this directory matching `/Users/edisonkpaul/Downloads/LUVZY_Mobile_Prototype_v23.html`.
- Owner: Codex
- Status: Complete

## Acceptance criteria

- Inventory every v23 page, account-specific rule, visible state, and interaction; implement or record blockers.
- Preserve design, local assets, and static-only behavior; no real APIs, payments, messaging, calling, or external integrations.
- Maintain feature-first Flutter architecture with swappable local repositories and coherent demo state.
- Create required project documentation and tests; run all available verification and report exact blockers.

## Done

- Confirmed target had only Flutter metadata/cache artifacts; no app source or Git repository.
- Inspected prototype CSS, JavaScript, route registry, account filters, forms, calls, stories, wallet, earnings and interactions; wrote exhaustive inventory to `PROTOTYPE_PARITY.md`.
- Extracted exact embedded logo, welcome video/poster, all eight offline portraits, and bundled all 15 unique story photos locally.
- Checked host architecture, macOS, Java, Android SDK packages, Xcode availability, and connected Android devices (none).
- Created Flutter feature-first app source, design tokens, local repository/state, router/shell, auth, discovery, chats, stories/posts, calls, wallet/earnings, profile/settings/safety/help and tests.
- Added required product and continuity documentation.
- Verified and installed official Intel/macOS 13-compatible Flutter 3.32.8 / Dart 3.8.1; created Android and iOS platform scaffolding.
- Implemented the local typed repository/data-source boundary, account-specific flows and reusable design/widgets; excluded phone contact from unencrypted preference persistence.
- Compared the welcome screen against v23 at 390×844 and saved both screenshots under `artifacts/parity/`.
- Final `dart format .`, `flutter analyze`, 13 unit/widget tests (40 `expect` checks), Android debug/release builds, Android manifest inspection and iOS plist syntax check pass.

## In progress

- Read-only reviewer found no defects; security review passed; judge’s terminology finding was corrected in test documentation. Judge could not rerun checks in its read-only sandbox; final verification ran in this session.
- Final APK sizes confirmed: debug 225,168,488 bytes; release 59,791,676 bytes. Continuity record integrity check passes.

## Pending / environment limits

- Native Android device/emulator journeys, iOS build/run, multi-route native screenshots and animation profiling require unavailable hardware/tooling.
- Flutter integration runner rejects Web targets; no Android device/emulator is attached.
- Xcode/CocoaPods are absent; no iOS build claim is made.

## Blockers / limitations

- Installed Flutter 3.44.9 fails to start on macOS 13.7.8 (reports minimum macOS 14.0).
- Xcode is unavailable; `xcode-select` points to Command Line Tools only.
- Android SDK is installed but `adb devices -l` lists no device; no emulator is installed/running.
- System Flutter 3.44.9 requires macOS 14; project uses verified Flutter 3.32.8 at `~/development/flutter-3.32.8/flutter`.

## Completion

- All requested source, local assets, docs, tests and Android APK artifacts are present. Native iOS/device/integration validation remains blocked by the environment and is documented in `docs/ai/verification.md` and `TESTING.md`.
