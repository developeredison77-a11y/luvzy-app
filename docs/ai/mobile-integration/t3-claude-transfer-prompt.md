# T3 Claude continuation prompt — LUVZY mobile integration

You are taking over the interrupted LUVZY production mobile integration. This is a **continuation**, not a new audit. Recover the exact state from the pushed repositories and their checkpoints before editing.

## Repositories and authoritative checkpoints

- `luvzy-backend` `main` at `156796a2270f8f815b61b7b4a70cdefe85cc4e91` (`git@github.com:developeredison77-a11y/luvzy-backend.git`).
- `luvzy-app` `feature/mobile-bloc-migration` at `c63593462931e695526559cf9f18a56b29d67b42` (`git@github.com:developeredison77-a11y/luvzy-app.git`). This is a **partial work-in-progress** commit, not a release.
- `luvzy-website` `main` at `6def081` when this task resumed; this mobile task did not modify it (`git@github.com:developeredison77-a11y/luvzy-website.git`). Check actual HEAD on arrival.
- The root meta repository `developeredison77-a11y/luvzy` has hundreds of pre-existing unrelated dirty code entries. Do not reset or stage them wholesale. Its `docs/ai/mobile-integration/` contains the cross-repository checkpoint. A copy is also in the app repository at `docs/ai/mobile-integration/`.

Read `AGENTS.md` and `docs/ai/mobile-integration/{current-task,handoff,verification,decisions,issues,feature-checklist,implementation-plan,wave-brief}.md`. Check source and Git against the records. The owner chose **English only**. This overrides the six-language clause in the earlier app plan/AGENTS history. Do not restore localization or generate translations. Preserve existing branding, UI and business rules. Never enable mobile Razorpay, Razorpay Live Mode, or `AGORA_PAID_ENFORCEMENT_VERIFIED` to bypass verification. Do not touch genuine user data or deploy publicly.

## Verified state at handoff

- Wave 1 Auth/Legal, Safety/Notifications/Support, and Calls was accepted at the prior checkpoint. The English-only cutover removed app-specific multilingual tooling and generated `AppLocalizations`, reusing the published English catalogue through `AppText`; framework-native Material/intl support remains. Private source backups exist only on the old Mac and are **not** in Git.
- W2a Profile/Discovery/Chat: backend profile response now adds viewer-scoped `following` on both website/mobile API aliases; app maps it, preserves absent-field compatibility, guards stale refreshes and reverts rejected toggles. Lead-run backend `WebsiteHomeApiTest` **17/17, 193 assertions**; Pint PASS. Lead-run Flutter Profile/Discovery/Chat **45/45**, scoped analyzer PASS. No device/live Reverb verification.
- W2c Wallet/Earnings/Host Plans/Spotlight: missing typed English copy and Earnings import fixed. Reproduced a wallet UI race (stale refresh showed 50 after server call balance 10), then added a generation guard. Lead-run combined W2c plus Stories repository tests **18/18**, scoped analyzer PASS. Financial/backend authority unchanged. W2c remains **PARTIAL** pending broader behavior and independent review.
- W2b Stories: data, repository, use cases and Blocs registered; preliminary create/mine/viewer/comments pages and routes added. Lead-run scoped analyzer PASS and its five repository tests PASS within the 18/18 run. Home feed integration, widget/visual parity, video lifecycle, report feedback and device runtime remain **unfinished/unverified**. Do not mark Stories screens complete.
- Backend mobile API alias `/api/mobile/v1` shares member routes/controllers with `/api/v1`; prior focused suite **21/21, 761 assertions**, SQLite in-memory. Existing Razorpay and financial security code was preserved. This is not a MySQL concurrency or live provider pass.
- No Android device/emulator was attached; no isolated Agora project is available. No live cross-platform chat/call or provider-side paid media termination was verified. Overall LUVZY release verdict remains **NOT READY**.

## Next execution sequence

1. Confirm branches, clean pushed worktrees, no active writer, and tool versions. On macOS 13 use pinned Flutter `~/development/flutter-3.32.8/flutter/bin/{flutter,dart}` if present; locate equivalent 3.32.8 on the new system. Use lockfiles. Never reset configured databases; use isolated synthetic data.
2. Run full Flutter analyzer and tests to identify integration failures after the partial Stories pages. Finish Stories Home feed, route wiring, visual parity and widget tests without redesign. Keep module scopes disjoint.
3. Complete Wave 3 Home/Shell/Settings and integration tests, then cutover Z: remove obsolete Riverpod paths, fix missing `assets/video/` declaration, validate release configuration and English-only references. Preserve compatibility and finance/security controls.
4. Independently review W2 follow, wallet race, Stories, auth, financial and realtime changes. Run focused regressions after each fix, then full Flutter suite, backend API suite, relevant website suite and Android build. Actual browser/device/provider checks must be recorded separately from code/tests. No numerical quality score without evidence.
5. Update `current-task.md`, `verification.md`, `issues.md` and `handoff.md` after each milestone. Push reviewed changes in logical commits. Do not publish/deploy. Record external blockers precisely and continue independent work.

## External owner inputs already given

- No isolated Agora staging project yet; keep paid calling readiness disabled.
- An Android device or emulator may be supplied, but none was connected at handoff. Final Android application ID was not provided.
- Owner will review legal drafts before publication.

If scope or plan conflicts with these decisions, use the latest explicit owner instruction and state the conflict in the checkpoint. Preserve all valid pushed implementation; do not restart the master production audit.
