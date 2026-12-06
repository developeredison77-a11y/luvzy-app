# Issues — mobile integration

| ID | Sev | Area | Issue | Status |
|---|---|---|---|---|
| MOB-001 | High | App/session | App ignores `verification_pending` and `host_terms_required`: a host who hasn't accepted new Host Terms (or a pending girl) gets bare 403s everywhere with no way forward. `/auth/me` already exposes `verification_status` and `host_terms`. | IMPLEMENTED in W1a (auth gate states and verification-pending / host-terms pages, tested); device unverified |
| MOB-002 | High | App/realtime | No Reverb client; chat/calls/unread rely on polling. | IMPLEMENTED in F0 (ReverbClient + RealtimeHub, polling fallback; tested with fakes); live socket unverified |
| MOB-003 | Med | Parity | Liked-you, matches, legal docs/FAQ, support, chat block (see feature-checklist) | IMPLEMENTED in W1/W2 (likes-received, matches, legal, support, chat block/unblock; tested); device unverified |
| MOB-004 | Med | Parity | Host plans, spotlight, coin order history (local-only settings toggles and the demo live-preview entry were removed at Z) | IMPLEMENTED in W2c (tested); independent financial/UI review and device run open |
| MOB-005 | Low | Backend | Encoded-slash bypass of explicit no-store on host financial routes (pre-existing) | FIXED + tested |
| MOB-006 | Low | Backend | Mobile logout toast differed from twin | FIXED + tested |
| MOB-007 | Low | App | `pubspec.yaml` declares deleted `assets/video/` (analyzer warning) | CLOSED (declaration removed at cutover Z; local empty dir deleted) |
| MOB-008 | Info | Ops | `route:cache` gives unnamed routes generated names; verify toast titles once with cached routes | OPEN (pre-existing) |
| EXT-1 | Blocker (external) | Calls | Paid Agora enforcement unverified on a staging Agora project (`AGORA_PAID_ENFORCEMENT_VERIFIED=false`) | Owner |
| EXT-2 | Blocker (external) | Release | Android release signing / final application ID; no device run | Owner |
| EXT-3 | Blocker (external) | Legal | Final legal text (Terms/Privacy/Guidelines marked draft) | Owner |
| EXT-4 | Blocker (external) | Payments | Mobile coin purchase disabled by design (Play billing policy) | Owner decision |
| MOB-009 | Low | Stories | `/stories/mine` (own stories management) is routed but nothing links to it; linking needs owner-approved entry point/copy | OPEN (owner) |
| MOB-010 | Low | Home/Shell | Earnings bottom tab opens the full-screen Earnings page (bottom nav hidden there); old app showed it inside the shell. Chosen default, revisit with owner | OPEN (owner) |
| MOB-011 | Process | Review | Cross-model second opinion unavailable: OpenCode review script crashes on Windows (cp1252 decode; then selects uninstalled Codex CLI with no OpenCode fallback) | BLOCKED (tooling) |
| MOB-012 | Info | Tests | Video story playback, app-lifecycle pause and `integration_test` journeys need a device; widget tests cover image stories and fake API only | OPEN (device) |
| MOB-013 | Low | Tests | Windows-only intermittent failures: `FakeHttpAdapter` left multipart file streams unread (temp-dir delete errno 32) and a support polling test used fixed sleeps | FIXED (adapter drains multipart streams; tests wait on observed state) |
| MOB-014 | Medium | Tests | Old-to-new test map (`test-map.md`): 266 old tests, 188 mapped, 29 partial, 5 dropped, 44 gaps (wallet purchase flow 20, chat 11, earnings 9, discovery 4); the code exists but those tests were not ported in W2 | CLOSED 2026-12-02 (88 new tests; no product defects found) |
| MOB-015 | Low | Wallet | Coin pack bonus line rendered "10 + 100 bonus coins" (argument order) | FIXED + tested 2026-12-06 |
| MOB-016 | Low | Stories | Reaction row overflowed 70 px at text x2 on 360 px | FIXED + tested 2026-12-06 |
| EXT-5 | Blocker (external) | Calls | No FCM push: a backgrounded app does not ring for incoming calls | Owner (Firebase project) |
| EXT-6 | Blocker (external) | Testing | No device here and the emulator needs a hypervisor driver (admin install + reboot); all UI evidence is widget tests | Owner manual test |
