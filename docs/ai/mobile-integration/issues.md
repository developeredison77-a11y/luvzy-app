# Issues — mobile integration

| ID | Sev | Area | Issue | Status |
|---|---|---|---|---|
| MOB-001 | High | App/session | App ignores `verification_pending` and `host_terms_required`: a host who hasn't accepted new Host Terms (or a pending girl) gets bare 403s everywhere with no way forward. `/auth/me` already exposes `verification_status` and `host_terms`. | OPEN → Batch B |
| MOB-002 | High | App/realtime | No Reverb client; chat/calls/unread rely on polling. | OPEN → Batch C (owner approved `web_socket_channel`) |
| MOB-003 | Med | Parity | Liked-you, matches, legal docs/FAQ, support, chat block (see feature-checklist) | IN PROGRESS → Batch A |
| MOB-004 | Med | Parity | Host plans, spotlight, coin order history, local-only settings toggles, demo live-preview entry | OPEN → Batch B |
| MOB-005 | Low | Backend | Encoded-slash bypass of explicit no-store on host financial routes (pre-existing) | FIXED + tested |
| MOB-006 | Low | Backend | Mobile logout toast differed from twin | FIXED + tested |
| MOB-007 | Low | App | `pubspec.yaml` declares deleted `assets/video/` (analyzer warning) | OPEN (trivial) |
| MOB-008 | Info | Ops | `route:cache` gives unnamed routes generated names; verify toast titles once with cached routes | OPEN (pre-existing) |
| EXT-1 | Blocker (external) | Calls | Paid Agora enforcement unverified on a staging Agora project (`AGORA_PAID_ENFORCEMENT_VERIFIED=false`) | Owner |
| EXT-2 | Blocker (external) | Release | Android release signing / final application ID; no device run | Owner |
| EXT-3 | Blocker (external) | Legal | Final legal text (Terms/Privacy/Guidelines marked draft) | Owner |
| EXT-4 | Blocker (external) | Payments | Mobile coin purchase disabled by design (Play billing policy) | Owner decision |
| MOB-009 | Low | Stories | `/stories/mine` (own stories management) is routed but nothing links to it; linking needs owner-approved entry point/copy | OPEN (owner) |
| MOB-010 | Low | Home/Shell | Earnings bottom tab opens the full-screen Earnings page (bottom nav hidden there); old app showed it inside the shell. Chosen default, revisit with owner | OPEN (owner) |
| MOB-011 | Process | Review | Cross-model second opinion unavailable: OpenCode review script crashes on Windows (cp1252 decode; then selects uninstalled Codex CLI with no OpenCode fallback) | BLOCKED (tooling) |
| MOB-012 | Info | Tests | Video story playback, app-lifecycle pause and `integration_test` journeys need a device; widget tests cover image stories and fake API only | OPEN (device) |
