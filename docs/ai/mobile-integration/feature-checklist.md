# Feature checklist — app vs website (audit 2026-12-01)

Status: PARITY = wired to real API like the website · PARTIAL · MISSING · DEMO = static/local · EXCLUDED = intentional.
Owner column: batch that closes it.

| Feature | Status at audit | Batch |
|---|---|---|
| OTP login / register / phone link, session me/logout | PARITY (now `/api/mobile/v1/auth/*`) | 0 ✅ |
| Profile view/edit, photo upload + review status, presence | PARITY | — |
| Discover / active profiles, random-call profiles | PARITY | — |
| Explore + filters | PARTIAL (no `online`/`mutual` scope) | A |
| Liked you (`/home/likes-received`) | MISSING (Likes screen shows favourites) | A |
| Matches (mutual) | DEMO (static copy) | A |
| Like / interest / follow / block from profile | PARITY | — |
| Chat list, thread, send, read, paid extensions | PARITY (unread derived from list) | — |
| Chat block/unblock (chat scope) | MISSING | A |
| Blocked list incl. chat scope | PARTIAL | A |
| Report member / story, account deletion | PARITY | — |
| Calls (audio/video, accept/reject/cancel/heartbeat/end/token, history, hide), random call | PARITY (app-only by design) | — |
| Lounge "live preview" / "Go live" demo | REMOVED at Z (Home keeps placeholder cards for layout parity) | — |
| Stories feed/mine/create/view/reaction/comments/replies/delete/report | Bloc module + Home rail implemented, widget-tested (image stories); video playback and lifecycle not run on a device; `/stories/mine` unlinked (MOB-009) | — |
| Notifications inbox, read, read-all, preferences | PARITY | — |
| Wallet balance, packages, transactions | PARITY | — |
| Coin purchase (Razorpay) | EXCLUDED (disabled in app by design; Play billing policy) | — |
| Coin order history list (`GET /wallet/orders`) | MISSING | B |
| Host earnings, withdrawals, payout account | PARITY | — |
| Host plans (list/current/select) | MISSING | B |
| Host Terms acceptance | MISSING | B |
| Spotlight / featured booking | MISSING | B |
| Legal docs (Terms/Privacy/Guidelines) | MISSING | A |
| Help / FAQ | DEMO (hardcoded) | A |
| Contact us / support requests | MISSING | A |
| Settings: notification and girl-only presence toggles, links, sign out | Implemented on server-backed state, widget-tested; local-only discoverable/quiet toggles removed; not device-tested | — |
| Home + shell (bottom nav, header, badges) | Implemented and widget-tested; Earnings tab opens full-screen page (MOB-010); not device-tested | — |
| Realtime (Reverb private channels) | IMPLEMENTED (F0 ReverbClient + RealtimeHub, polling fallback); live socket unverified | F0 |

Status column for rows marked PARITY reflects the 2026-12-01 audit; no readiness claim is made here. Overall verdict stays NOT READY (see current-task and verification).
