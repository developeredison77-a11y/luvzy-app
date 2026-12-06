# Decisions — mobile integration

## D8 (2026-12-03) Mobile coin purchase = Razorpay Test Mode for sideloaded debug builds only
- Owner chose: enable mobile Razorpay checkout in Test Mode for the debug/sideloaded APK only, reusing every backend order, signature, webhook, locking and reconciliation protection. This narrows the earlier "keep mobile Razorpay disabled" instruction for this purpose only.
- The Play Store build keeps mobile checkout off until Google Play billing (Play Billing or User Choice Billing enrolment) is configured; that remains an external blocker. Razorpay Live Mode stays disabled. Production must never honour the sideload switch.
- Calls: owner will test on phones manually (no USB device). `AGORA_PAID_ENFORCEMENT_VERIFIED` stays off until provider-side verification succeeds.

## D7 (2026-12-02) English-only mobile migration supersedes D6 localization clause
- The owner explicitly chose English only after the new app `AGENTS.md` and plan introduced six-language ARB tooling. The original LUVZY English-only requirement remains authoritative. Do not generate new translations or expose language selection. Preserve valid W1/W2 feature implementation and English catalogue text while removing app-specific multilingual infrastructure in a controlled cutover. D6's Bloc, GetIt, Dio, module architecture, brand styling and API decisions remain in force; only its six-language/localization clause is superseded.
- Before the cutover, feature writers may reuse existing English strings but must not add non-English locales. The lead owns cross-module string transformation and app/core/settings/l10n files to avoid overlapping Wave 2 module edits. Verify placeholders, plurals and date/number formatting; retain framework-native localization needed by Material widgets.

## D1 (2026-12-01) Mobile API = shared member route file under a second prefix
- `/api/mobile/v1/...` is defined by `luvzy-backend/routes/api/mobile.php`, which `require`s `routes/api/member.php` — the same file the website surface (`/api/v1`) requires. Route names: `mobile.` + website name.
- Why: one definition per member route → identical controllers, FormRequests, policies, middleware and rate-limit counters on both surfaces; no duplicated business logic; no drift. Separate mobile controllers were not added because responses are already client-neutral; add `App\Http\Controllers\Api\Mobile\*` only when a mobile response must differ.
- Mobile sign-in is `/api/mobile/v1/auth/*` (existing `AppAuthController`); website OTP, legacy email/password login and Razorpay/Agora webhooks are not on the mobile surface.
- `/api/v1/app/auth/*` and every `/api/v1` route stay for the website and installed older app builds. Breaking mobile changes → `/api/mobile/v2`.

## D2 Path/name-sensitive middleware uses `App\Support\ApiRoutes`
- `canonicalPath()` maps `api/mobile/v1/auth/*` → `api/v1/app/auth/*` and `api/mobile/v1/*` → `api/v1/*`; `canonicalName()` strips `mobile.`; `routeIs()` matches canonical names. Used by EnsureVerifiedMember, EnsurePrivateHostFinancialResponses, AttachApiActionToast/ApiActionToast, BroadcastMemberPageUpdates and the exception responder in bootstrap/app.php.

## D3 Server-generated media URLs stay on `/api/v1/...`
- Controllers build photo/media URLs with website route names. They are bearer-authorised and shared; the app re-roots any `/api/` URL on its configured host (`CustomerApi.resolveUrl`). Changing them would alter website payloads.

## D4 OpenAPI generated from the live route table
- `docs/api/generate-mobile-openapi.php` builds paths/params/auth/throttles from `route:list --json -v`; auth bodies and shared error schemas are explicit; domain payloads link to existing docs (`payments-and-calls-api.md`, `stories-api.md`, …). `MobileApiRoutesTest` fails if a route is missing from the spec.

## D5 Flutter SDK
- Use the pinned 3.32.8 at `~/development/flutter-3.32.8/flutter/bin` (matches `.flutter-version`, lockfile minimum). No upgrade to 3.44+/3.47 (cannot run on macOS 13; not required by the project).

## D6 (2026-12-01) Owner: adopt the full MIMO engineering rules in luvzy-app
- Source: `/Users/edisonkpaul/Documents/Own/vyu/Mimo-Mobile/AGENTS.md`; owner chose "Full MIMO rules" over neutral-only. Written for LUVZY as `luvzy-app/AGENTS.md`.
- Consequence: rewrite from Riverpod/CustomerApi/lib/features to flutter_bloc + GetIt `sl` + Dio `DioApiClient` + `ApiSupport` + `.env` + `lib/modules`, Quicksand, AppToast, 6-language ARB (en, ml, hi, ta, kn, te).
- Lead's interpretation (owner may override): MIMO "Product scope" and MIMO colour values are MIMO-specific and NOT applied — the LUVZY brief requires website parity (stories, chat, discovery) and preserving LUVZY's brand palette. Mechanisms (Palette, AppColors.of, Styles.quicksand*) are adopted with LUVZY values.
- App-side multilingual reverses nothing on the backend/website (they stay English-only per 2026-11-27); server-provided text is shown as received. Machine-drafted translations need native review.
- Batch A (Riverpod) stopped before review; kept only as an endpoint/behaviour reference. Backup of the pre-rewrite app diff: `backups/app-riverpod-baseline-20261201.patch` + `backups/app-riverpod-untracked-20261201.tgz`.
