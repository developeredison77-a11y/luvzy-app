# Decisions

## 2026-11-19 — Member safety and account closure (M3)

- New `features/safety` (repository, models, `BlockedMembersController`, report sheet, delete-account dialog); the Safety screen stays in `settings_screens.dart` and the account button in `profile_screens.dart`.
- The blocked list's next page is `items.length ~/ 20 + 1`, not `currentPage + 1`: unblocking pulls later members forward, so a plain increment would skip one member per unblock. Members already held are dropped by id.
- Unblocking reloads only discovery lists that are alive (`ref.exists`); `ref.invalidate` on an absent provider would create it and fetch for nothing.
- A duplicate report is read from the body (`duplicate: true`), not the 200/201 status, which `CustomerApi` does not expose.
- `CustomerApi.unauthorized` now emits the server's 401 message. `SessionState.notice` carries it to the welcome/login screens (one snackbar, then `clearNotice`). Laravel's bare "Unauthenticated." and empty messages produce no notice, so an ordinary expired token signs out silently as before. `_expire` ignores repeats once signed out so several rejected requests announce once.
- Account closure: dialog closes first, then `SessionController.markAccountClosed(message)` clears the device preferences, drops the session and the router goes to welcome with the confirmation. A 401 inside the dialog closes it (the sign-in screen explains why); a 422 stays inline using `errors.account`.
- "Delete local demo data" became "Delete local data": device-only, signed in afterwards (it previously reset role/name and `signedIn`, which left a signed-in member on the welcome screen), role/name/city are restored after clearing.
- Report is offered only on the member profile page; the story "Report" stays a separate content report (`/home/stories/{id}/reports`).

## 2026-11-19 — Real API for discovery, chat, stories, earnings and profile (M2)

- Date of birth is a hard gate: explore, profile detail, interactions, stories and chat all answer 403 until the member's profile has an adult date of birth and a city, and app registration stores neither. Edit profile and the post-registration setup screen therefore ask for the date of birth (`PATCH /home/profile` requires it) and discovery screens show a "Complete your profile" note on 403.
- `/home/active-profiles` and `/home/favorites` only identify members by an opaque `profile_key`. Calls and interest use the key endpoints; profile pages open only where a numeric id exists (explore, likes, chat). Likes list uses `GET /home/explore?favorites_only=1` for that reason.
- `/home/explore` has no liked/interested flags and `/home/profiles/{id}` has no call availability or rates: the detail screen merges the explore result passed as the route `extra` (call info) with the detail response (flags).
- Own bio, occupation and interests are only readable from `GET /home` (`profile`); `/app/auth/me` omits them.
- Matches and photo posts have no API: neutral empty states, no invented numbers. Goals and levels likewise.
- Chat: conversation id (not member id) is the `/chats/:id` route parameter; polling is 4 s while the thread is on screen and the app is resumed. A retry of the same draft reuses its idempotency key; contact-details rejections (422) are shown as the server words them.
- Withdrawals and extension purchases reuse their idempotency key until the server gives a definitive answer.
- `CustomerApi` gained `put`, `delete`, repeated list query values and `postMultipart` (streams files from disk, 2-3 minute timeout for uploads). Story reactions use the backend allow-list (❤️ 😂 😮 😍 😢 🔥), not the old prototype set.
- `imageAuthHeadersProvider` now depends on the session so avatars never reuse a previous member's token.
- Removed fixtures: sample people, story, chat, home metric and earnings data, the demo withdrawal flow. `personById` stays only as a neutral placeholder for the Safety lists.

## 2026-11-19 — Wallet, Razorpay and Agora wiring (M1)

- Registration sends free-text `city` (backend `RegisterCustomerRequest` no longer accepts `city_id`; the cities endpoint was removed). Screen keeps its City field, now a text input.
- Session is resolved at startup with `GET /app/auth/me`; GoRouter redirects by session status (`/boot` while unknown). Offline with a stored token keeps the session; a 401 clears the token and signs out.
- Plugins sit behind `RazorpayGateway` and `RtcEngineGateway` so purchase and call state machines are unit tested with fakes. Call logic lives in `ActiveCallController`; the call screen only renders its state.
- Incoming-call polling (3 s, foreground only) runs for girl accounts only, because calls are boy to girl; widen the check in `IncomingCallController.build` if the backend allows more.
- Outgoing calls use `GET /home/random-call-profiles` (`profile_key`) for direct calls and `random: true` for the random card. Sample-profile call buttons in discovery show a notice instead of faking a call.
- Cleartext HTTP is allowed only by the debug manifest. Release builds refuse non-HTTPS base URLs (`--dart-define=LUVZY_API_BASE_URL=https://...`).
- permission_handler pinned to 12.0.1: 13.x/14.x Android plugin build scripts fail with Flutter 3.32.8 (Kotlin DSL `compilerOptions`).
- `ios/Podfile` added (platform 12.0, permission_handler camera/microphone macros). Not built: no Xcode on this host.

## 2026-11-13 — OTP request registration result (SUPERSEDED by OTP-first registration handoff)

- **Area:** Flutter App login.
- **Decision:** Historical behavior routed unlinked numbers to registration before OTP verification. Superseded: all valid numbers receive OTP, and the App routes new numbers only after successful verification and a one-time registration token.
- **Approved by:** User request for registration routing when a phone has no active account.
- **Recorded by:** Codex.

## 2026-11-12 — Notifications API integration

- User approved both Flutter and website integration. Use Laravel Sanctum bearer token auth in Flutter; persist only through OS secure storage. Do not use SharedPreferences/local JSON for credentials. Other demo features remain local.
- Historical decision superseded by phone OTP sign-in and OTP-first registration; email/password remains only for existing-account phone linking and legacy auth endpoints. Android emulator defaults to `http://10.0.2.2:8002` for debug builds; set `--dart-define=LUVZY_API_BASE_URL=https://...` for iOS/physical devices and production.

## 2026-11-10 — Pin Flutter 3.32.8 on Intel macOS 13

- System Flutter 3.44.9 cannot start on macOS 13.7.8. Selected official stable Flutter 3.32.8 x64 / Dart 3.8.1; verified archive SHA-256 `8bc345f85565346a02b2afa190a58bba5f1ee17aa64233f595c4e8e319efa23d`.
- Pinned camera 0.11.2+1 because 0.11.1+2 is unavailable from Pub and the resolver recommends 0.11.2+1. This requires Android API 23 and NDK 27.0.12077973.
- Removed inherited Android microphone, storage and network-state permissions from the release manifest; camera hardware stays optional because the preview has an unavailable-camera fallback.
- Persist mock state through typed `DemoRepository`/`LocalDemoDataSource`; keep phone contact ephemeral because SharedPreferences is not encrypted.

- Keep the supplied prototype unchanged and treat its v23 HTML, CSS, JavaScript, inline SVG, embedded data assets, and declared profile fixtures as the source of truth.
- Static phase only: all auth, chat, stories, calls, wallet, and withdrawals remain explicit local simulations. No backend or payment/network integrations.
- Use Riverpod for app state and declarative routing with a small route set; use immutable typed models and local repository implementations.
- Use Flutter stable 3.32.8 x64 if its official archive runs on the host; retain the incompatible system Flutter 3.44.9 untouched.
- Bundle source portraits and prototype data-URI assets locally; use system Inter-compatible fallback because prototype has no linked font file.
- Bundle source portraits and story photos as offline assets; only user-initiated local image/video selection and camera preview use device media APIs. No camera/microphone stream is transmitted.
- Platform icons use Material symbols to approximate the prototype SVGs; exact colors and core layout tokens are centralized in `AppTokens`.

## 2026-11-13 — Phone-only registration and managed cities (luvzy-app)

- Registration requires a backend-issued OTP challenge, then name, active city ID, profile type and adult consent. Email, DOB and password are removed from App/Website signup UI.
- Keep App and Website auth controllers, FormRequests and city endpoints split. Share the challenge, city directory and registration services.
- City options come from active admin-managed rows. Seed important India cities and Kerala district centers; Kochi is the stable default and cannot be deactivated, renamed or moved.
- Preserve legacy `/api/v1/auth/register` compatibility. Phone-only accounts store a random hashed password and nullable email; verified phone values are written internally without broadening User mass assignment.

## 2026-11-13 — OTP-first registration proof (luvzy-app)

- A valid phone enters the same OTP request/verify flow whether it is an existing or new number. Do not reveal account existence until OTP verification succeeds.
- Existing account verification authenticates normally. A verified unlinked number gets a registration-only token made from ten random decimal digits plus sixteen random alphanumeric characters.
- Persist only a keyed HMAC of the registration token; bind it to the phone fingerprint, client-specific login challenge and ten-minute expiry; cap token guesses at five; consume it atomically when creating the account. The registration UI submits that token and shows no OTP entry.

## 2026-11-30 — Coin checkout double lock on Android/iOS (luvzy-app)

- Razorpay Checkout in the app needs two locks: the server must report `payments.enabled` for the app platform (`X-Client-Platform` header), and the build must set `--dart-define=LUVZY_RAZORPAY_CHECKOUT=true` (default false, `kRazorpayCheckoutCompiledIn`). With the lock off the wallet shows "Coin purchases are not available in the app yet.", `buy()` never calls `POST /wallet/orders` and the plugin gateway is not created.
- Android Razorpay stays off until Google Play user choice billing enrolment, Play Billing products and external transaction reporting are verified. Until then `UnavailableAlternativeBilling` is the default; a real `AlternativeBillingChoice` must supply the `external_transaction_token` the server requires. No Play programme approval is assumed.
