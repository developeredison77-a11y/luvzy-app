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
| Lounge "live preview" | DEMO (labelled demo) | B (decide: remove or keep labelled) |
| Stories feed/mine/create/view/reaction/comments/replies/delete/report | PARITY | — |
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
| Settings toggles discoverable/quiet (local only) | PARTIAL | B |
| Realtime (Reverb private channels) | MISSING in app — polling only | C (needs package decision) |
