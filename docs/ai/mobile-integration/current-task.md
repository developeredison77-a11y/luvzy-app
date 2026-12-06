# Current task — Luvzy mobile production integration (started 2026-12-01)

## 2026-12-03 Functional fixes, UI and website parity (Claude lead, T3) — IMPLEMENTED, device verification open

Owner brief: 14 reported items (home overflow, skeletons, Active Users page, random-call card, sticky random call, calls, payments, story upload UI, button loading, story pause removal, home parity, earnings gating, parity, security preservation). Risk level 3 (payments, call initiation, earnings authorization).

Read-only findings (4 explorers, 2026-12-03):
- Overflow: `home_page.dart` fixed `SizedBox(height: 173)` strip; `active_member_tile.dart` Column with `Spacer` + 48px tap-target button cannot grow with text scale.
- Parity: website Home order = hero (greeting, Start Random Call, Explore People, Today's Activity) → Active Girls/Boys (limit 20, "View all online" → `/online`) → Random Video Calls banner (boys) → Stories → Featured Spotlight (+ status/promotion) → Liked you (6). Mobile placeholders (role toggle, profile/posts/goal/level/quick-links/activity, presence and wallet cards) are not on the website.
- `/online` = `GET home/explore?online_only=1&page=&per_page=24` (already on `/api/mobile/v1` via the shared route file).
- Earnings: backend already 403s non-hosts (`HostEarningsService::eligibleHost`, `HostCallPlanController::eligibleHost`); the app tab is unconditional (`shell_tabs.dart`), so the fix is client gating plus a route redirect.
- Calls: paid calls refuse with 503 because `AGORA_PAID_ENFORCEMENT_VERIFIED`, `AGORA_CUSTOMER_ID/SECRET` and `AGORA_NCS_SECRET` are absent (only App ID and Certificate set). No push/full-screen ring for backgrounded apps (no FCM). Both are external blockers; flags stay off.
- Payments: three locks (app `LUVZY_RAZORPAY_CHECKOUT`, server platform/Play-enrolment flags, Play external-transaction token). Backend key is Razorpay test mode.

Work packages (disjoint ownership):
- W1 shared UI kit: `lib/shared/widgets/skeletons.dart`, `gradient_button.dart` (+ tests).
- W2 calls + shell: shared random-call launcher, sticky button in `ShellPage`, Earnings tab/route gating, Calls page reuse.
- W3 home: parity rework, overflow fix, clickable random banner (after W1/W2/W4 APIs exist).
- W4 discovery: `/online` Active Users page.
- W5 stories: remove Pause control, upload screen redesign with preview and progress.
- W6 payments (level 3): backend sideload Test Mode switch + app debug billing binding (decision D8).
- W7 skeleton/button adoption in remaining modules (after W1).

Progress (2026-12-03):
- W5 stories DONE: Pause control removed (long-press hold + lifecycle/TickerMode/modal holds kept); upload screen redesigned (drop area, photo/video preview, replace/remove, caption, determinate progress via Dio onSendProgress, inline retry). `flutter test test/modules/stories` 100 pass.
- W4 Active Users DONE: `/online` shell route reusing ExploreBloc (`ExploreScope.onlineNow`, online_only=1, per_page=24), search/age/action filters, paging, role-based card actions incl. mobile calls. discovery tests 32 pass.
- W1 loading kit DONE: shimmer skeleton primitives (one shared clock, reduce-motion static, `Skeletons.animate` off in tests), stable-size busy GradientButton/AppOutlineButton, BusySpinner. shared tests 19 pass.
- W6 payments DONE after fix round 1 (security + Fable reviewer + tester): server switch `RAZORPAY_SIDELOAD_TEST_CHECKOUT` honoured only with literal true, APP_ENV local/testing, dev-host APP_URL (shared `App\Support\DevHost`), test mode and `rzp_test_` key; sideload orders marked `sideload_test`, never Play-reported; app `alternativeBillingFor` ignores the flag in release builds; release script rejects any value but empty/`false`. Backend 321 payment/OTP tests pass; wallet 53 pass. Second opinion BLOCKED again (codex not installed, MOB-011).
- Emulator: installed (android-34 x86_64) but cannot start — no hypervisor driver (`-accel-check` 6); needs admin install + reboot. Device verification remains owner-manual.
- Backend full suite run by tester: 7 story/route failures were concurrent-phpunit flakes (67/67 pass in isolation) plus the known Defender case.

Completion (2026-12-06):
- W2 calls/shell, W3 Home, W7a/W7b skeleton adoption DONE. Reviewer round 2 findings 1-7 applied (Home `limit=20`, `/online` bottom inset, story delete busy reset, Explore withdraw clears like and interest, featured detail tied to the current featured id, grid padding, single shimmer ticker); reviewer re-check PASS.
- Lead fixes after review and judge: wallet pack text showed "10 + 100 bonus coins" (argument order in `walletPackCoinsWithBonus`); featured-interest rollback guarded against a spotlight change mid-request; story reaction row no longer overflows at text x2 (equal slots); Home boy-card Interest label keeps its font size (ellipsis plus tooltip instead of FittedBox); whole Calls-page random card is tappable through the shared `RandomCallAction`; `readRole` required (no service lookup in the widget); safety realtime test waits on observed state.
- Independent tester PASS (full suite 820 x2, adversarial tests, backend 1553 with the known Defender failure). Judge NEEDS-FIX only for one timing flake (fixed); all 15 items met. Final lead run: analyze clean, format clean, full suite 825 pass twice.
- Still blocked: device runtime (no USB device, emulator lacks a hypervisor), paid calls (Agora REST/NCS secrets and verification flag), background ring (no FCM), Play billing enrolment, Razorpay webhook tunnel, cross-model second opinion (MOB-011). Overall verdict NOT READY.

## 2026-12-02 Test-gap closure and re-judge (Claude lead, T3)

- Judge NEEDS-FIX on Z was resolved: `FakeHttpAdapter` now drains multipart request streams (the unread upload file stayed locked on Windows, failing 2 of 3 full runs with errno 32); the create-story upload test advances the fake clock; the support polling test waits on observed state with deadlines; docs corrected; `test-map.md` maps all 266 deleted old tests.
- MOB-014 closed: 88 new tests ported the 44 missing scenarios (wallet purchase 20, earnings 9, chat 11, discovery 4); no product defects found. App `main` commits 55a6512 and 6e9e1f9.
- Re-judge PASS: analyze clean, format clean, full suite 713/713 in 3 consecutive runs, no `lib/` change in the test-only commits, checkout enabled only in test-local constructors.
- Still open (blocked here): Android build after the plugin-set change, device runs (journeys, video stories, lifecycle, calls, realtime), live API/Reverb/Agora, cross-model second opinion (MOB-011), owner items MOB-009/MOB-010 and EXT-1..4. Overall verdict NOT READY.

## 2026-12-02 Cutover Z (Claude implementer, T3)

- Deleted the old Riverpod implementation: `lib/features/**` and `lib/app/**` (68 files), 13 old core files (customer_api, app_widgets, app_tokens, demo_config, local_data_policy, app_navigation, app_failure, core/utils/validators, english_text, english.g, message_format, plural_rules, date_text), 18 old root tests and `test/support/{fakes,harness}.dart`. `test/fakes/support/` kept. Every remaining `lib/core` file is referenced by new code.
- pubspec: removed `flutter_riverpod`, `shared_preferences`, `camera` (new code uses only `permission_handler` for camera access), the `assets/video/` declaration, and the stale description; `pubspec.lock` only dropped 16 packages plus a relaxed SDK constraint range, no version changes.
- `lib/main.dart` no longer re-exports `LuvzyApp`; 38 unused `AppText` members removed (87 lines).
- `tool/build_android_release.sh` now fails fast unless `.env` exists, `LUVZY_API_BASE_URL` starts with `https://`, and `REVERB_SCHEME=https` whenever `REVERB_HOST` is set. Values are never printed.
- Results: blocker grep clean except one intentional non-code match (storage key string `luvzy_customer_api_token`, kept for stored-token compatibility); analyze no issues; full suite 625 pass in the implementer's final runs (intermittent failures were later traced and fixed, see the Z review bullets); `check_rules.sh` PASS; format clean. `flutter build apk --debug` not possible here (no JAVA_HOME / Android SDK). No device, live API, Reverb or Agora runtime. Overall verdict remains NOT READY.

- Z review: tester re-ran (analyze clean, format clean, blocker grep clean, lockfile removals only) and found one timing flake in `test/modules/support/support_test.dart` ("polls while live updates are down", fixed 60 ms wait; failed 1 of 3 full runs). Reviewer PASS with 1 medium: the release `.env` guard took the last duplicate key while `flutter_dotenv` keeps the first. Lead fixes: the guard now rejects duplicated `LUVZY_API_BASE_URL`/`REVERB_HOST`/`REVERB_SCHEME` (key name only in the message; 5 scratch cases behave as intended); the support test waits for observed polls and a quiet window instead of fixed sleeps (5/5 isolated passes). Stale issue statuses MOB-001 to MOB-004 corrected from source.

## 2026-12-02 Windows continuation (Claude lead, T3) — Stories, Wave 3 S/H/T

- Recovered: backend `main` 156796a, website `main` 6def081, app `main` f0a89ae, all clean. Windows Flutter 3.32.8 at `C:\Users\user\sdk\flutter-3.32.8\bin`; packages fetched with `pub get --enforce-lockfile`; local gitignored `.env` copied from `.env.example` (public placeholders only).
- Baseline on Windows: full analyzer only the known `assets/video/` warning; full suite 727 pass / 3 known old Riverpod failures.
- Architect plan (read-only) accepted with defaults: Earnings tab leaves the shell (full-screen page), Settings top-level with AppBar, Home keeps placeholder cards but drops "Go live", `/stories/mine` stays unlinked (flag), presence toggle girls only, `camera` removed at Z, chats badge on bottom nav.
- Lead pre-dispatch: profile `WatchPresence` use case (presence applied by the server after each successful `SetPresence`); AppText getters for settings links, story report fallbacks and `settingsScreenUnavailable`.
- S (Stories) implemented: rail Bloc/widget for Home, viewer lifecycle hold (background, covering route, modal), report toast with server message, timer `mounted` guard, style pass; 95 stories tests.
- H (Home + Shell) implemented: `/home` now resolves inside a shell with bottom nav and header (boy balance live via wallet changes and call balance reports, girl presence toggle with revert, notification and chat badges); wallet page scenarios ported; 48 new tests. H4 (My profile watches `WatchPresence`) deferred to the T2 writer.
- T1 (Settings) implemented: `/settings` with notifications and girl-only presence toggles, links, sign out; 24 tests.
- Lead integrated run: analyzer only the known warning; full suite 889 pass / 3 known old failures. Widget tests only; no device, live API, Reverb or Agora runtime.
- T2 journeys: `test/journeys/` runs J1 (welcome to Home with bottom nav) and J2 (boy: My profile, Settings, notifications toggle, sign out) on the real `appModules` over the fake API; `integration_test/app_journeys_test.dart` runs the same journeys on a device (analyzes clean; not run, no device). H4: My profile follows `WatchPresence`.
- Review gate: reviewer PASS with 1 medium (shell header stayed without role actions forever if the first profile load failed) and 2 low (stories rail `loadingMore` stuck after a failed background reload; shell unread counts without stale-response guards). All three fixed by the lead; an independent tester added regression tests and proved each fails when its fix is reverted. Security PASS, no findings (client balance/rate only phrase the call screen; server enforces presence, earnings, media auth). Cross-model second opinion BLOCKED: the OpenCode review script first crashed on cp1252 decoding, then (with UTF-8 forced) tried the uninstalled Codex CLI without falling back to OpenCode models.
- Next: commit and push this milestone, then cutover Z.

## 2026-12-02 transfer checkpoint — owner requested push and handoff

- Stop feature writes and transfer to another T3 Claude system. W2a completed its focused follow-state repair; lead reran Profile/Discovery/Chat 45/45 PASS and scoped analyzer PASS. Backend additive follow response passed 17/17 tests (193 assertions) including website/mobile aliases; Pint PASS.
- W2c is PARTIAL: added typed English copy, fixed Earnings import and Wallet stale-refresh race. Lead reran Wallet/Earnings/Host Plans/Spotlight plus Stories repository tests **18/18 PASS** and combined scoped analyzer PASS. Full device/live API/financial and UI review remains open.
- W2b Stories is PARTIAL: repository/use cases/Blocs registered, preliminary create/mine/viewer/comments pages and routes added; Home feed integration, visual parity, lifecycle handling and page/widget tests remain open. Lead combined scoped analyzer PASS and repository tests 5/5 within the 18/18 run. Do not mark Stories screens verified.
- Wave 3 (Home/Shell/Settings/integration tests), cutover Z (old Riverpod removal, assets/video cleanup, release config), broad regression, independent security/review/judge and device/runtime verification remain NOT TESTED. English only; no localization restore. No Android device or isolated Agora project. Overall release verdict remains NOT READY.
- Three nested repositories and the root meta repository have separate Git histories. Root meta checkout contains hundreds of pre-existing unrelated code changes; transfer must commit only task-scoped changes in the nested app/backend repositories and task docs, leaving other root modifications intact. Do not stage `.env`, keystores or private backups.

## 2026-12-02 Codex continuation after interrupted turn

- Recovered shared checkout and prior checkpoint. No Claude, Flutter test, or analyzer process remained; previous W2 agents were resumed with disjoint app module scopes. Existing uncommitted app/backend changes were preserved. English-only decision remains authoritative.
- Confirmed Discovery follow-state defect: `MemberProfileBloc` did not receive current viewer's follow status on profile reload. Backend `HomeController::profile` now returns an additive, viewer-scoped top-level `following` boolean, and `WebsiteHomeApiTest` checks absent, reverse-direction, and owned follow state on both `/api/v1` and `/api/mobile/v1`. Focused backend suite 17/17 PASS (193 assertions); Pint PASS. W2a has implemented the Flutter field/Bloc/revision-guard change and is completing its focused checks. No other backend mobile API contract was changed.
- W2c previously reported scoped analyzer PASS and focused W2c tests 9/9 plus Earnings 4/4; these are agent-reported until lead rerun. Stories, W3 and cutover Z remain open. No device is attached, so Android runtime and live Agora remain unverified.
- W2a follow-state update and focused Profile/Discovery/Chat work completed within its disjoint scope. Lead independently reran the combined Flutter suite **45/45 PASS** and scoped analyzer **PASS**. Tests cover reopened followed profile, unfollow, legacy absent-field fallback, rejected interaction rollback, and stale refresh racing a toggle. Broader widget/live API/realtime/device coverage remains open. W2b Stories is now the only writer on Stories files; W2c continues its independent financial module tests.
- W2c reproduced a wallet presentation race: a stale in-flight refresh overwrote a newer server-reported call balance (regression expected 10, observed 50). W2c is applying a scoped generation guard and rerunning its focused tests. No server billing rules are changed. W2b found Stories has no pages/feed Bloc and the legacy viewer/comments UI is embedded in a large Home screen; it is porting the existing behavior within its module scope.

## 2026-12-02T02:26:45Z Codex recovery after Claude rate limit

- Owner: Codex lead; risk level 3. Recovery began from source, Git and the latest Wave 1 checkpoint. `luvzy-app` is on `feature/mobile-bloc-migration` at `544fe07` with 73 unstaged/untracked/deleted entries and no staged entries; `luvzy-backend` is on `main` at `e828a74` with 14 uncommitted mobile API entries; website `main` at `6def081` is clean. No worktree switch or destructive Git action. A Claude process remained open with tooling attached at recovery, although the app tracked diff/status hashes stayed stable during read-only inspection. Source writes are held until that session closes.
- Read-only specialist recovery: W2a Profile, Discovery and Chat code largely exists; Profile has module tests, Discovery and Chat do not. W2c Wallet, Earnings, Host Plans and Spotlight code largely exists but has no migrated module tests. W2b Stories has data/domain/Bloc files but its module is still a route/page stub; Chat code is present but untested. This supersedes any inference that a terminated agent's work was wholly lost, and none of Wave 2 is accepted yet.
- Independent W2a scoped analyzer (`flutter analyze lib/modules/profile lib/modules/discovery lib/modules/chat`, pinned 3.32.8) passed. Lead-run W2c scoped analyzer failed with 158 issues, including missing generated English getters and an undefined `GetEarningsOverview` import. No W2 runtime API, browser or device pass is claimed. Preserve previously verified Razorpay and mobile checkout-disabled behavior.
- The owner explicitly confirmed **English only** for this migration, overriding the six-language section of the newly added app `AGENTS.md` and the multilingual parts of the migration plan. No further translations should be generated. An English-only cutover plan is under read-only architecture review; do not discard valid W1/W2 code while adapting its strings.
- The owner closed the interrupted Claude task; its stale CLI process was gracefully terminated after the private backup and stable Git hash check. `ps` then showed no Claude PID 47702. Updated app `AGENTS.md` English-only section and marked the plan/wave brief multilingual clauses superseded. Next: assign disjoint English-only cutover and W2 test work, then W2 source completion, focused checks, full regression and independent review.
- Follow-up verification: `flutter test test/modules/profile` on pinned 3.32.8 **FAILED: 24 passed, 4 failed**; a captured expanded rerun **FAILED: 25 passed, 3 failed**. Failures vary across presence revert, realtime/call reload request counts and sign-out, so W2a needs a root-cause investigation before acceptance. A missing legacy `assets/video/` declaration warning appeared. Treat W2a's analyzer PASS as compilation only. `adb devices -l` listed no device. Read-only architecture review recommends deferring a single-writer English-only typed-copy conversion until module writers stop, preserving the existing English catalogue and all plurals/parameters; no source conversion has started.
- Read-only debugger reproduced one Profile failure alone and traced the variable failures to tests waiting a fixed 30 ms for asynchronous Dio/Bloc work. Correct tests by awaiting observable completed states and requests, not a longer sleep or serial execution. `flutter analyze --no-pub lib/modules/stories` failed with three issues: two undefined story-status English accessors and an unsupported `errorFallback` argument in `story_media_view.dart:41`. Stories remains unregistered and untested.
- Backed up current localization-related source/catalogue before removal to private 0600 archive `~/.luvzy/backups/mobile-english-cutover-20261202T023649Z/localization-source.tgz` (175 entries; SHA-256 `f0989d64d58a9e21c984224984e0da6bb58749dae571607d15c4606706a20910`). Verified archive contains no `.env`, signing key or credential file. No source removal yet.
- Execution resumed with disjoint writers after Claude exit: one Flutter developer owns the single-writer English-only text conversion across app/core/module text references; one independent tester owns only `test/modules/profile/**` to replace fixed 30 ms test waits with observable completions. No W2 feature source writer overlaps the global conversion. W2c and Stories source completion follow the text cutover; broad regression and judge remain pending.
- Mid-implementation checkpoint: the English-only writer has removed the generated app-localization API in its worktree, so targeted tests can temporarily fail to compile until shared helpers are converted. Its scope was expanded only for six shared text widgets, W1 localization-dependent tests and `test/fakes/support/**`; it must not touch W2 module tests. The Profile tester changed only `test/modules/profile/my_profile_bloc_test.dart`, replacing fixed 30 ms waits with observable state/request completion; formatting passes, but execution is deferred until the shared helper compiles. No test PASS is claimed yet.
- Writer-reported progress (lead acceptance pending): English text tests pass 6/6, auth gate/navigation tests pass 10/10, and the updated rules script passes. Search of migrated `lib` and W1 tests/helpers finds no `AppLocalizations`, `AppLanguage` or `context.l10n` references. The unfinished W2c/Stories code still references 135 distinct missing typed English copy names (`/tmp/luvzy-cutover-missing.txt`). Profile tester-reported targeted suite now passes 28/28 after the shared helper update; lead rerun remains pending. W1 widget suites are still running.
- English-only cutover writer completed: generated app localization, language picker/state/preference, ARBs and multilingual tooling removed; fixed English `AppText` reuses the published catalogue, with native Flutter delegates and `intl` retained. Writer-run English copy tests 6/6, auth gate/navigation 10/10, W1 scoped analyzer PASS, rules PASS. Lead independently ran combined English copy + Profile tests **34/34 PASS**, `git diff --check` and rules PASS. App-wide analysis still fails because W2c/Stories source was interrupted and refers to 135 missing typed English names plus one missing Earnings import and Story widget argument. No device pass. The writer disclosed `dart format` touched 12 pre-existing untracked W2c files without intended text edits; no pre-format copy exists to prove whitespace-only changes. Preserve and independently review those files; do not revert.
- Recovery archive after English cutover, before W2 source completion: private 0600 `~/.luvzy/backups/mobile-w2-recovery-20261202T030238Z/source.tgz`, SHA-256 `f45c1c9dfcdcfb52c248a0c70df32648f64b8828aab8aef8842f2519da0bbfb6`, contains source/tests/tools/fonts but no `.env` or signing files. W2a Profile test repair is scoped to `test/modules/profile/my_profile_bloc_test.dart`; it awaits observable completions and lead-run 34/34 includes its 28 tests.
- W2c writer reports the 135 missing typed English members were added from the existing website catalogue and screens, including two Stories status labels, and the missing `GetEarningsOverview` import was fixed. Focused analyzer and W2c behavior tests are still in progress; no PASS is claimed yet. No financial rates or checkout controls were changed in this step.
- W2a writer reports 12 new focused Discovery/Chat tests in four files; combined Profile/Discovery/Chat suite **40/40 PASS**, scoped analyzer and format PASS. Tested filters/scopes, profile interactions, paging/deduplication, chat API request shape, purchased allowance with zero wallet, insufficient-balance rejection, duplicate submit and idempotent retry. No W2a production source changed. Widget/realtime/device scenarios remain under investigation; lead recheck pending.

- Provider: Claude Code (lead/orchestrator). Risk level 3 (auth surface, authorization middleware, financial routes shared).
- Goal: dedicated versioned mobile API (`/api/mobile/v1`), app switched to it, website-parity features in the Flutter app, independent test/review/judge, final ratings.
- Constraints: website `/api/v1` contract unchanged; preserve unrelated uncommitted backend financial work (Calls/Chat/Payments/Wallet services + Financial/Razorpay tests, another session); no commit/push; no migrations; tests only on in-memory SQLite.

## Checkpoints

### 2026-12-01 — environment + audit
- `luvzy-app` working tree had 176/179 tracked files deleted on disk (HEAD 544fe07 intact). Owner approved restore; `git restore .` → clean tree identical to HEAD. Owner's answer was cut off ("restore, but should kee…"); clarification pending.
- Flutter: Homebrew 3.44.9 cannot run on macOS 13.7.8 (VM needs 14). Lockfile needs Flutter ≥3.32.8 / Dart ≥3.8.1. Pinned SDK already present: `~/development/flutter-3.32.8/flutter/bin` (Dart 3.8.1) — runs here.
- Parity audit (explorer): see `feature-checklist.md`.

### 2026-12-01 — Batch 0: mobile API surface (DONE, under review)
- Backend: `routes/api/member.php` (shared member routes), `routes/api/mobile.php`, `app/Support/ApiRoutes.php`, middleware canonicalisation, OpenAPI `docs/api/mobile-v1.openapi.yaml` + generator, tests.
- App: `apiPathPrefix = '/api/mobile/v1'`, auth `/auth/*`, tests updated.
- Verification: see `verification.md`.

### 2026-12-01 — direction change (owner)
- Owner pointed at MIMO AGENTS.md and chose full MIMO rules → app architecture rewrite (D6). Batch A stopped; architect planning the migration (module map, core, packages for Flutter 3.32.8, l10n, disjoint batches).

### 2026-12-01 — migration plan approved, F0 running
- Architect plan saved as `implementation-plan.md` (lead decisions a–h at top). Branch `feature/mobile-bloc-migration` created in luvzy-app (no commits).
- F0 foundation (flutter-dev) running: packages, core (DioApiClient, Reverb client, storage, l10n tooling), shared style/widgets, DI/router composition, app language page, ARB import of 759 keys × 6 languages.
- Next: Wave 1 (auth+legal | safety+notifications+support | calls) in parallel after F0 is green; then Wave 2, Wave 3, cutover Z, then tester/reviewer/security/judge.
- Owner/ops item: add app origin to backend `REVERB_ALLOWED_ORIGINS` and set `REVERB_ORIGIN` in app `.env`.

### 2026-12-01 — F0 accepted, Wave 1 running
- F0 verified by lead: analyze 1 known warning only; check_arb 776 keys × 6; check_rules pass on new dirs; token key `luvzy_customer_api_token` unchanged; flutter test 366 pass / 3 fail (old-code tests broken by the stopped Batch A; deleted at cutover); debug APK built (agent). Accepted extras: `fake_async` dev entry (already locked), `analysis_options.yaml`, local gitignored `.env`.
- Open from F0: `tool/build_android_release.sh` must require `.env` with https/wss (assign at Z); `integration_test` rewrite (W3b); `docs/l10n-review.md` from `tool/l10n/machine_drafted.json` (Z).
- Wave 1 running in parallel (shared brief `wave-brief.md`): W1a auth+legal, W1b safety+notifications+support, W1c calls.

### 2026-12-02 — W1b reported PASS (lead verification pending end of wave)
- safety/notifications/support on Bloc + real API; 107 new tests; 36 old tests ported (auth-owned session tests handed to W1a). No core changes, no packages.
- Integration: `AccountClosedHandler` (safety domain) must be implemented by auth — requested from W1a.
- Follow-ups: contact-form prefill for host-plan change (W2c); support "live" check reads ReverbClient.isConnected (consider RealtimeHub getter at Z); delete-account "understood" checkbox from website not ported (decide at review).

### 2026-12-02 — W1c reported PASS (lead verification pending end of wave)
- calls module on Bloc: 89 old call tests ported 1:1 + 23 new; no native changes; demo Lounge removed; server-authoritative billing/duration/exhaustion unchanged.
- Cross-wave needs recorded: (1) W2a discovery must supply the girl "active members + interest toggle" list for the Calls page (dropped from calls, no slot yet); (2) W2a profile reloads on `WatchCallActivity` IncomingRingEnded/IncomingListeningResumed; use `startCall(context, StartCallRequest.callee(...))` for call buttons (profile/chat), not the bare use case; (3) W2c wallet/W3a shell subscribe `WatchCallActivity` (CallBalanceReported, CallFinished); wallet must provide `AppRoutes.wallet`; (4) optional core change: `cacheWidth` on `AuthNetworkImage` for CallBackdrop; (5) stray `test/modules/auth/zz_debug_test.dart` (W1a) must be deleted before W1a finishes.
- Device-only unverified: Agora join, foreground service, permission prompts, locked-screen ring.

### 2026-12-02 — Wave 1 ACCEPTED (lead-verified)
- W1a auth+legal, W1b safety+notifications+support, W1c calls all PASS. Lead run: format 0 changed (299 files), analyze only known assets/video warning, check_arb 897 keys × 6, check_rules pass, no stray probe/debug tests, `flutter test` 679 pass / 3 fail (the same 3 old Riverpod tests, deleted at cutover).
- W1a notes: AccountClosedHandler implemented (EndSession), gate pages/routes allowlist per state, setup page lives in auth (own PATCH /home/profile; W2a may switch it to profile UpdateMyProfile), welcome no longer uses assets/video. Testing tip: blocs doing real I/O in widget tests must be built inside `tester.runAsync`.
- Wave 2 launching: W2a profile+discovery, W2b chat+stories, W2c wallet+earnings+host_plans+spotlight.

### Superseded plan (kept for history)
- Batch A (flutter-dev): liked-you, matches, legal docs + FAQ, support requests, chat block/unblock + chat-scope blocked list.
- Reviewer + security on Batch 0.
- Next: Batch B (host plans + Host Terms acceptance, spotlight, coin order history, settings toggles), Reverb realtime client decision, tester + judge.
