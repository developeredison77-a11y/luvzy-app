# Handoff — mobile integration (Claude lead, 2026-12-01)

## Functional fixes and website parity — 2026-12-06 (read this first)

Owner brief items 2-16 are implemented on app `main` and backend `main` (see `current-task.md` top and `verification.md` top). Decision D8: Razorpay Test Mode only for the sideloaded debug APK (app `.env` `LUVZY_RAZORPAY_CHECKOUT=true` and `LUVZY_SIDELOAD_TEST_BILLING=true`, backend process env `RAZORPAY_ENABLED=true RAZORPAY_MODE=test RAZORPAY_SIDELOAD_TEST_CHECKOUT=true` on a dev host with an `rzp_test_` key). Release builds reject the flag. Live Mode stays off.

Open: owner device test of the APK (Home strip at large text, sticky pill, random call start, story upload, Test Mode purchase); paid calls need Agora REST/NCS credentials plus provider verification before `AGORA_PAID_ENFORCEMENT_VERIFIED`; no FCM ring; Play billing enrolment for a store build; Razorpay webhook needs a public tunnel (reconcile runs every 5 minutes via `schedule:work`); MOB-011. Overall verdict NOT READY.

## Windows T3 Claude continuation — 2026-12-02 (read this first)

App `main` now carries Stories finish, Wave 3 (Home, Shell, Settings, journeys) and cutover Z; see `current-task.md` (top) and `verification.md` (top) for commits and counts. The old Riverpod tree, its tests, `flutter_riverpod`, `shared_preferences`, `camera` and the `assets/video/` declaration are gone. Windows toolchain: Flutter 3.32.8 at `C:\Users\user\sdk\flutter-3.32.8\bin` (not on PATH); no Java/Android SDK and no device, so `flutter build apk` and `integration_test` cannot run here.

Open: Android debug/release build on a machine with the SDK (plugin set changed at Z); device runs of the journeys, video stories, lifecycle pause, calls and realtime; live API and Reverb against an isolated backend; independent financial/UI review of W2c; cross-model second opinion (tooling blocked, MOB-011); owner items MOB-009/MOB-010 and EXT-1..4. Do not enable mobile Razorpay, Razorpay Live Mode or `AGORA_PAID_ENFORCEMENT_VERIFIED`. Overall verdict NOT READY.

## T3 Claude transfer — 2026-12-02 (Codex lead)

Pushed checkpoints: backend `main` `156796a2270f8f815b61b7b4a70cdefe85cc4e91`; app `feature/mobile-bloc-migration` `c63593462931e695526559cf9f18a56b29d67b42`. Website `main` remained unchanged. The root meta repository contains substantial pre-existing unrelated dirty code; only this task's documentation is eligible for a root commit. See `t3-claude-transfer-prompt.md` for the ready-to-paste continuation brief.

Owner requested a pushed, recoverable handoff to another system. The current authoritative work is English-only Flutter Bloc migration with a dedicated `/api/mobile/v1` alias; the old six-language plan is superseded by decision D7. Read `current-task.md` and `verification.md` first, then `issues.md`, `feature-checklist.md`, `decisions.md`, `implementation-plan.md` and `wave-brief.md`. Git commits/branches after push are reported in the final handoff response; check actual HEAD before editing.

Completed focused work: W1 accepted; W2a Profile/Discovery/Chat focused tests 45/45 and analyzer PASS; backend profile follow-state response and tests 17/17 (193 assertions); W2c plus W2b repository tests 18/18 and combined scoped analyzer PASS. W2c and W2b are **PARTIAL**, not accepted. Stories preliminary pages require visual parity, Home feed and lifecycle work. W2c wallet stale-refresh fix requires independent financial/UI review. Wave 3, cutover Z, full suite, Android/device, live API, Agora and final judge remain open. No production readiness claim.

Immediate next actions: verify checkout and clean push state; run full Flutter analyzer/test to expose cross-module integration failures; finish Stories and W3 with non-overlapping ownership; complete Z and remove old Riverpod tree; run UI/device and live backend checks when available; independently review authorization/financial paths; update checkpoints after each milestone. Do not restore multilingual localization, enable mobile Razorpay, alter live-mode/Agora paid enforcement flags, modify genuine data, or fabricate runtime evidence. Existing private source backups stay on the original Mac and are not pushed.

## Codex recovery note — 2026-12-02T02:26:45Z

The prior handoff is historical and predates the accepted Wave 1 checkpoint and interrupted Wave 2 implementation. See the top of `current-task.md` and `verification.md` for reconstructed state. W2a/W2c modules are substantially present without their functional test suites; W2b Stories has no routes/pages. W2c scoped analysis currently fails. The owner confirmed English-only, overriding the new app AGENTS.md multilingual rule. A Claude process was still open at recovery; no source edits are authorized in the same files until it closes. Preserve the app branch's uncommitted work and backend mobile API work; do not restore the older Batch A plan below.

Read first: `current-task.md`, `issues.md`, `feature-checklist.md`, `decisions.md`, `verification.md` in this folder.

## Git state (nothing committed or pushed; owner approves commits)
- luvzy-backend `main` a9c035e + uncommitted. MINE: `app/Support/ApiRoutes.php`, `routes/api/{member,mobile}.php`, `routes/api.php`, `routes/api_wallet.php`, `routes/api_calls.php`, `bootstrap/app.php`, `app/Http/Middleware/{BroadcastMemberPageUpdates,EnsureVerifiedMember,EnsurePrivateHostFinancialResponses,AttachApiActionToast}.php`, `app/Support/ApiActionToast.php`, `docs/api/*`, `tests/Feature/MobileApi/*`, `tests/Unit/ApiRoutesTest.php`. NOT MINE (another session's Razorpay/financial work — preserve): `app/Services/**`, `tests/Feature/{ChatPayPerUseTest,FinancialMySql*,Razorpay*}`, `tests/Support/FinancialMySqlWorker.php`, `docs/ai/latest-audit/**`, `docs/razorpay-integration.md`, `tool/`.
- luvzy-app `main` 544fe07: working tree restored from HEAD on owner approval, then the 7 root .md docs re-deleted on owner request (keep deleted). Uncommitted: `/api/mobile/v1` switch (customer_api.dart, fakes, tests) + Batch A (flutter-dev) files.
- luvzy-website: untouched by this task.

## Tooling
- Flutter: `~/development/flutter-3.32.8/flutter/bin/{flutter,dart}` (Homebrew 3.44.9 cannot run on macOS 13).
- Backend tests: `php artisan test` (in-memory SQLite). Never migrate/seed the configured DB.

## Next exact actions
1. Review Batch A result; run format/analyze/test.
2. Batch B (flutter-dev): session gates for `verification_status=pending` and `host_terms.status=required` + global 403 code handling (MOB-001); host plans; Host Terms acceptance (`POST /host-terms/acceptance {version}`); spotlight; coin order history; settings toggles; remove demo live-preview entry.
3. Batch C (flutter-dev, disjoint files): Reverb client on `web_socket_channel` (owner approved), private channels `App.Models.User.{id}` and `App.Members.{role}` via `POST /api/broadcasting/auth`; feed chat/unread/incoming-call/page-update refresh; polling fallback.
4. tester + reviewer + security on A/B/C, then judge; write `final-audit.md`.

## Update 2026-12-01 (later): direction changed to full MIMO rules
- Plan: `implementation-plan.md`. Branch luvzy-app `feature/mobile-bloc-migration`. Batch order F0 → W1 (3 parallel) → W2 (3) → W3 (2) → Z → reviews/judge.
- Resume: check which batch last reported green in `current-task.md`; verify with `git status` + `flutter analyze` + `flutter test` (pinned SDK) before continuing. The old Riverpod tree stays until Z.
