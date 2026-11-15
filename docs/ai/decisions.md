# Decisions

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
