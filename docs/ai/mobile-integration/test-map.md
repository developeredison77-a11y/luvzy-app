# Test map: old Riverpod tests to the new stack

Date: 2026-12-02

The 18 old Riverpod test files were deleted at cutover Z. This page maps each old test, read from commit `3b4607a` (`git show 3b4607a:test/<name>_test.dart`), to its equivalent under `test/modules/**`, `test/core/**` or `test/journeys/**`, or states why it has none.

Method: every old test (group and name) was extracted from the old file and matched against the names and bodies of the new tests. Most ports kept the old test name, so a same-name test is a MAPPED row. Renamed or reshaped tests were found by searching for endpoint paths, assertion values and behaviour words. New test paths below are relative to `test/`. Nothing was run; this is a static comparison of test source.

Statuses: MAPPED = clear equivalent. PARTIAL = the behaviour is covered differently or only in part (the row says how). DROPPED = removed on purpose (reason given). GAP = no equivalent test found.

Counts for 266 old tests at first mapping: MAPPED 188, PARTIAL 29, DROPPED 5, GAP 44. After the MOB-014 gap closure (2026-12-02, 88 new tests in wallet, earnings, chat and discovery): GAP rows closed 44; remaining GAP 0.

## call_controller_test.dart (44 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| outgoing call: ring, answer, heartbeat warnings, server end | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| hanging up while ringing cancels the call and frees the engine | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a call the other side declined ends without notifying the server | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| permission denial throws before any server call | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| insufficient coins (422) reports required coins and balance | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| 409 busy, 403 blocked and 503 disabled map to start failures | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| callee accepting joins the channel and hangs up with POST /end | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| RTC events: remote video, reconnecting, token renewal, peer leaves | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a lost connection ends the call as connection_lost | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| banned by the server with a terminal call: no end request | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| disconnected with a token or ban reason concludes; a plain leave does not | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| failed while the server still runs the call ends it as connection_lost, once | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| an unreachable server also ends it as connection_lost | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a server-ended call shows the server reason, sends no end | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a call the server still runs ends as a hangup | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| an unreachable server falls back to the hangup too | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a late poll result for an earlier call cannot end the next | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a peer that rejoins within the grace keeps the call going | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| grace expiry checks the server and shows its reason | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| grace expiry with the call still live ends it as connection_lost | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| hanging up during the grace cancels its timer | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| onRequestToken fetches and applies a fresh token | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a failing renewal is retried with a backoff, then succeeds | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| renewal gives up after three retries | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| retries stop when the call finishes | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| 409 on renewal runs the server check | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a well-funded call does not heartbeat at a minute boundary | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a low balance asks the server exactly at zero, then at most once a second | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| the server ending it for coins closes the call at once | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| hanging up before the horizon cancels the exhaustion timer | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a new call is not touched by the previous call's timer | MAPPED | modules/calls/active_call_bloc_test.dart: same test (name has an escaped apostrophe, so it reads blank in listings) |
| a top-up seen by the horizon heartbeat keeps the call going and stops further early checks | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a callee never fires it | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| speaker starts on for video, off for audio, and toggles | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| starts when the join begins and stops when the call ends | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| callee video call starts with the camera and stops on a server-ended call | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| disposing the controller stops it | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| a refused service never breaks the call | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| mute, camera and flip drive the engine | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| disposing the controller releases the engine | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| girl accounts poll every 3 seconds and can accept | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| declining rejects on the server and does not resurface | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| polling pauses in the background and resumes in the foreground | MAPPED | modules/calls/active_call_bloc_test.dart: same name |
| boy accounts never poll for incoming calls | MAPPED | modules/calls/active_call_bloc_test.dart: same name |

## call_history_test.dart (7 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| sends DELETE /calls/{id} | MAPPED | modules/calls/calls_page_test.dart: same name |
| surfaces the server message when the call is still live | MAPPED | modules/calls/calls_page_test.dart: same name |
| reports a network failure | MAPPED | modules/calls/calls_page_test.dart: same name |
| hides the call on the server and keeps it gone | MAPPED | modules/calls/calls_page_test.dart: same name |
| restores the row and shows the server message on 409 | MAPPED | modules/calls/calls_page_test.dart: same name |
| restores the row and shows a message on a network error | MAPPED | modules/calls/calls_page_test.dart: same name |
| ringing and ongoing calls cannot be swiped away | MAPPED | modules/calls/calls_page_test.dart: same name |

## call_live_screen_test.dart (28 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| ringing shows the avatar and never the remote video | MAPPED | modules/calls/live_call_page_test.dart: same name |
| a connected video call shows the remote video full-bleed | MAPPED | modules/calls/live_call_page_test.dart: same name |
| an incoming call that is still connecting says CONNECTING | MAPPED | modules/calls/live_call_page_test.dart: same name |
| an audio call shows the avatar screen with the clock | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the End call button hangs up | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the system back button hangs up too | MAPPED | modules/calls/live_call_page_test.dart: same name |
| low balance shows the floating banner | MAPPED | modules/calls/live_call_page_test.dart: same name |
| low balance without a countdown uses the fallback text | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the local preview drags, stays on screen and snaps to a corner | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the local preview shows a placeholder when the camera is off | MAPPED | modules/calls/live_call_page_test.dart: same name |
| no overflow: ${config.$1} | MAPPED | modules/calls/live_call_page_test.dart: same name |
| shows a full-screen ring with Accept and Decline | MAPPED | modules/calls/live_call_page_test.dart: same name |
| an audio call is announced as audio | MAPPED | modules/calls/live_call_page_test.dart: same name |
| no overflow: ${config.$1} | MAPPED | modules/calls/live_call_page_test.dart: same name |
| reduced motion: ripple and wave do not animate | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the ripple runs while ringing and stops once connected | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the audio clock is not in a live region | MAPPED | modules/calls/live_call_page_test.dart: same name |
| preview corners clear the pill, banner and controls (390x844) | MAPPED | modules/calls/live_call_page_test.dart: same name |
| preview corners clear the pill, banner and controls (844x390) | MAPPED | modules/calls/live_call_page_test.dart: same name |
| preview corners clear the sections on 360x640 at 1.3x text | MAPPED | modules/calls/live_call_page_test.dart: same name |
| a ring unfocuses a focused text field | MAPPED | modules/calls/live_call_page_test.dart: same name |
| the incoming buttons stay above an open keyboard | MAPPED | modules/calls/live_call_page_test.dart: same name |
| M1: the live call screen opens at once and outlives the launching tile | MAPPED | modules/calls/live_call_page_test.dart: same name |
| F6: the live screen has one speaker button that toggles | MAPPED | modules/calls/live_call_page_test.dart: same name |
| M1: a refused call closes the live screen and the reason is shown | MAPPED | modules/calls/live_call_page_test.dart: same name |
| M1: accepting an incoming call opens the live screen before the join | MAPPED | modules/calls/live_call_page_test.dart: same name |
| M3: a join that fails before the screen is shown leaves with the reason | MAPPED | modules/calls/live_call_page_test.dart: same name |
| M4: an incoming poll that was in flight at sign-out is dropped | MAPPED | modules/calls/live_call_page_test.dart: same name |

## chat_test.dart (18 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| lists conversations with search and page, opens by participant | MAPPED | modules/chat/chat_repository_test.dart: conversation search and open preserve server allowance |
| messages use before_id / after_id and send carries the key | PARTIAL | modules/chat/chat_repository_test.dart: history, send, read and extension preserve idempotency and server prices (before_id, limit and the send key are asserted; after_id is not) |
| loads history, marks incoming read and pages older messages | PARTIAL | modules/chat/chat_repository_test.dart (history paging, PATCH read) at repository level; ThreadBloc load and mark-read are not tested |
| polls every 4 seconds only while active and appends new messages | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| keeps polling on the interval until paused | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| a failed send keeps its key for the retry; a new draft gets a new one | PARTIAL | modules/chat/thread_bloc_test.dart: uncertain send retry reuses idempotency key (retry key reuse only; the new-draft new-key case is not asserted) |
| surfaces the contact-details rejection and keeps the draft | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| a sent message reloads the wallet for a limited sender | PARTIAL | modules/shell/shell_test.dart: coins spent in a chat reload the balance (shell reloads the balance; the thread-side trigger is not tested) |
| buying an extension updates the allowance and refreshes the wallet | PARTIAL | modules/chat/chat_repository_test.dart: extension request and server prices only; no bloc test for allowance update or wallet refresh |
| an insufficient-coins answer is flagged for the top-up prompt | MAPPED | modules/chat/thread_bloc_test.dart: server insufficient balance rejects without inserting a message; modules/chat/chat_repository_test.dart: blocked state and insufficient-funds rejection are preserved |
| conversation list renders server data, search and unread | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| conversation list shows the empty state | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| conversation list shows the error state | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| thread shows messages, read receipts and the low-message warning | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| thread shows the purchase prompt, top-up CTA and send errors | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| thread shows an error state with retry | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| polling pauses while the app is in the background | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |
| sending shows the server rejection under the field | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/chat/{thread_polling_test,thread_page_test,chats_page_test}.dart, same or equivalent name |

## customer_api_test.dart (17 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| GET sends bearer token, JSON accept header and encoded query | MAPPED | core/api/dio_api_client_test.dart: same name |
| requests carry X-Client-Platform: android, ios on iOS | MAPPED | core/api/dio_api_client_test.dart: same name |
| POST and PATCH send JSON bodies with a JSON content type | MAPPED | core/api/dio_api_client_test.dart: same name |
| unauthenticated calls do not reach the network | MAPPED | core/api/dio_api_client_test.dart: same name |
| 422 exposes the message and per-field errors | MAPPED | core/api/dio_api_client_test.dart: same name |
| 422 keeps extra fields such as required_coins and balance | MAPPED | core/api/dio_api_client_test.dart: same name |
| 409 and 503 surface the server message | MAPPED | core/api/dio_api_client_test.dart: same name |
| 401 on an authenticated request clears the token and notifies | MAPPED | core/api/dio_api_client_test.dart: same name |
| non-JSON error pages fall back to a readable message | MAPPED | core/api/dio_api_client_test.dart: non-JSON error pages fall back to a kind without a message (copy now chosen by failure kind) |
| empty success bodies decode to an empty map | MAPPED | core/api/dio_api_client_test.dart: same name |
| transport failures become friendly exceptions | MAPPED | core/api/dio_api_client_test.dart: transport failures become network and timeout kinds; core/localization/failure_messages_test.dart |
| OTP login stores the token; registration_required does not | MAPPED | modules/auth/auth_repository_test.dart: same name |
| resolveUrl re-roots API URLs on the configured base | MAPPED | core/api/media_auth_test.dart: resolveMediaUrl re-roots API URLs on the configured base |
| image requests carry the token only for the API origin | MAPPED | core/api/media_auth_test.dart: same name |
| PUT and DELETE use their verbs; list query values repeat the key | MAPPED | core/api/dio_api_client_test.dart: same name |
| postMultipart carries uploads, fields and the bearer token | MAPPED | core/api/dio_api_client_test.dart: same name |
| the real transport writes a well-formed multipart body | MAPPED | core/api/dio_api_client_test.dart: same name |

## demo_state_test.dart (4 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| state JSON round-trips account role and settings | DROPPED | Local demo state and shared_preferences removed; role comes from the server Account (covered by modules/auth/auth_gate_bloc_test.dart and session_test.dart) |
| older saved state with removed sample fields still loads | DROPPED | Local demo state removed; nothing is saved locally |
| server account data is mirrored locally and persisted | DROPPED | Local mirror removed; the account is read from the server (modules/auth/auth_repository_test.dart: /auth/me is read into the account and its gate) |
| local discoverability and notification preferences persist | DROPPED | Local discoverability/quiet preferences removed by decision; the notifications preference is a server setting, covered by modules/settings/settings_bloc_test.dart and settings_page_test.dart |

## discovery_test.dart (17 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| explore sends filters, pagination and repeated actions[] | MAPPED | modules/discovery/discovery_repository_test.dart: explore sends scoped filters and maps pagination and media (asserts actions[], favorites_only, per_page) |
| default filters add nothing but page and per_page | PARTIAL | modules/discovery/discovery_repository_test.dart: online and mutual scopes send only their own scope (omitted params asserted; the all-defaults request is not) |
| interaction and profile-key endpoints use PUT with active | MAPPED | modules/discovery/discovery_repository_test.dart: received likes and profile actions use server responses |
| active profiles parse rates and keep the opaque key | PARTIAL | modules/discovery/discovery_repository_test.dart: explore sends scoped filters... (videoRate parsed; the opaque key is only used in the PUT test) |
| loads, paginates without duplicates and flags a 403 | MAPPED | modules/discovery/explore_bloc_test.dart: pagination removes duplicate members and scope change reloads page one; failed first load can be retried (403 Profile incomplete) |
| filters reset the list and 403 marks the profile incomplete | PARTIAL | modules/discovery/explore_bloc_test.dart: scope change reloads page one; failed first load can be retried (403). Filter-change reset is not tested separately |
| applies the change and reverts when the server refuses | MAPPED | modules/discovery/active_members_bloc_test.dart: active member interest succeeds and a refused withdrawal reverts; modules/discovery/member_profile_bloc_test.dart: profile loads server state, and a refused like reverts |
| explore renders server profiles and filters | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/discovery/discovery_pages_test.dart, same or equivalent name |
| explore shows the error state with retry | PARTIAL | modules/discovery/explore_bloc_test.dart: failed first load can be retried (bloc only; page not tested) |
| explore asks to complete the profile on 403 | PARTIAL | modules/discovery/explore_bloc_test.dart and discovery_repository_test.dart: 403 Profile incomplete reaches the caller (page copy not tested) |
| discover shows the deck and sends a like | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/discovery/discovery_pages_test.dart, same or equivalent name |
| profile detail shows server data and call buttons | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/discovery/discovery_pages_test.dart, same or equivalent name |
| the video button starts a real call to that member | PARTIAL | modules/home/home_page_test.dart: Connect on an active member places a call by profile key (Home path; the profile-detail video button is not tested) |
| profile detail shows an error when the profile is gone | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/discovery/discovery_pages_test.dart, same or equivalent name |
| likes list comes from explore favorites_only | PARTIAL | modules/discovery/discovery_repository_test.dart: explore sends scoped filters... asserts favorites_only=1 for the liked scope (LikesPage not tested) |
| girls send interest from the discover deck | PARTIAL | modules/home/home_page_test.dart: girl: sends interest to an active boy; modules/discovery/active_members_bloc_test.dart (Home path; the discover deck is not tested) |
| CustomerApiException from the repository keeps the server message | MAPPED | modules/discovery/discovery_repository_test.dart: server authorization failure reaches caller (Failure.serverMessage) |

## earnings_test.dart (14 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| rupee formatting handles whole, fractional, negative and missing | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| parses overview, statistics, chart and eligibility | PARTIAL | modules/earnings/earnings_module_test.dart: server eligibility and masked payout data are retained (eligibility only; overview, statistics and chart are not parsed in any test) |
| parses nested paginators and the payout account | PARTIAL | modules/earnings/earnings_module_test.dart: server eligibility and masked payout data are retained (payout account only; paginators not tested) |
| no payout account yields null | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| saves a payout account and creates a withdrawal with the right bodies | MAPPED | modules/earnings/earnings_module_test.dart: withdrawal sends amount and idempotency key, payout details remain body-only |
| a non-host gets a 403 error | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| withdrawal retries reuse the key; a different amount gets a new one | PARTIAL | modules/earnings/earnings_module_test.dart: lost withdrawal response retries with same key and guards duplicate submission (a different amount getting a new key is not asserted) |
| loads more transactions without losing the first page | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| renders server earnings, activity, payout account and withdrawals | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| shows the non-host state on 403 | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| shows an error state with retry | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| blocked withdrawals explain why and disable the button | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |
| requests a withdrawal from the sheet | PARTIAL | modules/earnings/earnings_module_test.dart: WithdrawBloc tests (lost response retry, amount pattern); the withdraw page is not tested |
| saving a payout account shows server field errors | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/earnings/{earnings_test,earnings_pages_test}.dart, same or equivalent name |

## image_auth_headers_test.dart (2 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| PeerAvatar sends the token to the API host only | MAPPED | core/shared/member_media_test.dart: MemberAvatar sends the token to the API host only (widget renamed) |
| MemberPhoto sends the token to the API host only | MAPPED | core/shared/member_media_test.dart: same name |

## notifications_retry_test.dart (5 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| category switches request the server filter and reset pagination | MAPPED | modules/notifications/notifications_test.dart: same name |
| intermediate page failure remains retryable after refresh | MAPPED | modules/notifications/notifications_test.dart: same name |
| refreshes the first page and removes overlapping ids | MAPPED | modules/notifications/notifications_test.dart: same name |
| loads older notifications and retries a failed page | MAPPED | modules/notifications/notifications_test.dart: same name |
| retry reloads the inbox after a temporary failure | MAPPED | modules/notifications/notifications_test.dart: same name |

## profile_test.dart (16 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| merges /auth/me with the /home profile and re-roots the photo | MAPPED | modules/profile/profile_repository_test.dart: same name |
| falls back to the account fields when /home is unavailable | MAPPED | modules/profile/profile_repository_test.dart: same name |
| update sends exactly the fields the backend accepts | MAPPED | modules/profile/profile_repository_test.dart: same name |
| presence and photo status use their endpoints | MAPPED | modules/profile/profile_repository_test.dart: same name |
| photo upload is multipart under profile_image and maps 202 to pending | MAPPED | modules/profile/profile_repository_test.dart: same name |
| save patches then reloads and mirrors the city locally | PARTIAL | modules/profile/edit_profile_bloc_test.dart: save patches, lets the session re-read the account and finishes (the local city mirror was removed with demo state) |
| field errors from the server reach the caller | MAPPED | modules/profile/edit_profile_bloc_test.dart: field errors from the server reach the page |
| presence toggles optimistically and reverts when refused | MAPPED | modules/profile/my_profile_bloc_test.dart: same name |
| a photo upload ends in the pending review state | MAPPED | modules/profile/edit_profile_bloc_test.dart: same name |
| a refused upload keeps the previous status and rethrows | MAPPED | modules/profile/edit_profile_bloc_test.dart: a refused upload keeps the previous status and reports the failure |
| my profile shows server data and the photo review state | PARTIAL | modules/profile/my_profile_bloc_test.dart: loads the profile and the photo review state (bloc only; no page test) |
| my profile shows an error state with retry | PARTIAL | modules/profile/my_profile_bloc_test.dart: a failed load shows the failure and Retry loads again (bloc only) |
| edit profile loads values and saves them with the API fields | PARTIAL | modules/profile/edit_profile_bloc_test.dart: loads the profile and the photo state; save patches...; profile_repository_test: update sends exactly the fields the backend accepts (no page test) |
| edit profile requires a date of birth and shows server errors | PARTIAL | modules/profile/edit_profile_bloc_test.dart: the date of birth and city are checked before anything is sent; field errors from the server reach the page (bloc only) |
| edit profile shows an error when the profile cannot load | PARTIAL | modules/profile/edit_profile_bloc_test.dart: a failed load shows the failure and Retry loads again (bloc only) |
| setup after registration saves the date of birth, bio and interests | MAPPED | modules/auth/register_setup_pending_test.dart: setup: saves the details; failures are reported; modules/auth/auth_repository_test.dart: setup saves the first-profile details with the account city |

## safety_test.dart (31 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| blocked sends paging and reads members and meta | MAPPED | modules/safety/safety_repository_test.dart: same name |
| unblock uses DELETE /safety/blocked/{id} | MAPPED | modules/safety/safety_repository_test.dart: same name |
| a new report (201) sends category, details and block | MAPPED | modules/safety/safety_repository_test.dart: same name |
| empty details and no block are left out of the body | MAPPED | modules/safety/safety_repository_test.dart: same name |
| a repeated report (200) is flagged as a duplicate | MAPPED | modules/safety/safety_repository_test.dart: same name |
| a refused report (422) carries the field message | MAPPED | modules/safety/safety_repository_test.dart: same name |
| closing the account sends DELETE and drops the token | MAPPED | modules/safety/safety_repository_test.dart: same name |
| closing without a reason omits it | MAPPED | modules/safety/safety_repository_test.dart: same name |
| a refusal (422 errors.account) keeps the session | MAPPED | modules/safety/safety_repository_test.dart: same name |
| loads the first page, then continues from the right page | MAPPED | modules/safety/safety_repository_test.dart: same name |
| unblocking before loading more does not skip a member | MAPPED | modules/safety/safety_repository_test.dart: same name |
| unblocking reloads a discovery list that is on screen | PARTIAL | Replaced by design: other modules refresh from the realtime update (comment in modules/safety/safety_repository_test.dart, unblocking removes the member and reports it once). Discovery-side refresh is not tested |
| a failed unblock keeps the member and reports the message | MAPPED | modules/safety/safety_repository_test.dart: a failed unblock keeps the member and reports the failure |
| a 401 "not active" signs out locally and keeps the message | MAPPED | modules/safety/safety_repository_test.dart: a 401 "not active" drops the token and reports the message |
| startup with a closed account shows the same message | MAPPED | modules/auth/session_notice_test.dart: same name |
| a plain expired token signs out without a notice | MAPPED | modules/auth/session_notice_test.dart: same name |
| the notice is cleared once shown and by the next sign-in | MAPPED | modules/auth/session_notice_test.dart: same name |
| closing the account signs out with the confirmation | MAPPED | modules/safety/safety_repository_test.dart: closing the account tells the session owner with the confirmation; modules/auth/session_notice_test.dart: account closed (AccountClosedHandler) |
| safety center lists blocked members and unblocks one | MAPPED | modules/safety/safety_screens_test.dart: lists blocked members and unblocks one |
| safety center shows the empty state | MAPPED | modules/safety/safety_screens_test.dart: shows the empty state |
| safety center shows the error state and retries | MAPPED | modules/safety/safety_screens_test.dart: shows the error state and retries |
| safety center pages with Load more | MAPPED | modules/safety/safety_screens_test.dart: pages with Load more |
| profile detail reports a member with category and block | MAPPED | modules/safety/safety_screens_test.dart: reports a member with category, details and block |
| a repeated report says it was already reported | MAPPED | modules/safety/safety_screens_test.dart and modules/stories/story_viewer_page_test.dart: same name |
| a refused report shows the server message | MAPPED | modules/safety/safety_screens_test.dart: a refused report (429) shows the message and stays open |
| needs DELETE typed, then closes the account | MAPPED | modules/safety/safety_screens_test.dart: same name |
| shows the 422 message and stays signed in | MAPPED | modules/safety/safety_screens_test.dart: same name |
| cancel leaves the account alone | MAPPED | modules/safety/safety_screens_test.dart: same name |
| delete local data is device-only and keeps the account | DROPPED | Local demo state removed; no 'Delete local data' action exists in lib/ (grep finds none) |
| the sign-in screen shows the notice once | MAPPED | modules/auth/session_notice_test.dart: same name |
| help points to the real safety actions | MAPPED | modules/support/support_test.dart: same name |

## screens_test.dart (5 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| wallet shows server balance, packs, history and starts Checkout | MAPPED | modules/wallet/wallet_page_test.dart: shows the server balance, packs and history and starts Checkout |
| wallet shows the unavailable state when payments are off | MAPPED | modules/wallet/wallet_page_test.dart: shows the unavailable state when the server has payments off |
| wallet shows neutral copy when the lock is off | MAPPED | modules/wallet/wallet_page_test.dart: shows neutral copy when the checkout lock is off |
| live call screen renders the ringing state from controller state | MAPPED | modules/calls/live_call_page_test.dart: same name |
| registration sends a free-text city and the account type | MAPPED | modules/auth/register_setup_pending_test.dart: same name |

## session_test.dart (9 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| starts unknown, then unauthenticated when there is no token | MAPPED | modules/auth/session_test.dart: starts checking, then signed out when there is no token; auth_gate_bloc_test: bootstrap / no token |
| a stored token is validated with GET /auth/me | MAPPED | modules/auth/session_test.dart: same name |
| a rejected token (401) is cleared and the member is signed out | MAPPED | modules/auth/session_test.dart: same name |
| an unreachable server keeps the token and continues offline | MAPPED | modules/auth/session_test.dart: same name |
| a later 401 from any call signs the member out | MAPPED | modules/auth/session_test.dart: same name |
| markAuthenticated after login signs in and syncs the role | PARTIAL | modules/auth/session_test.dart: signing in with a code signs in; signing out signs out. Role now comes from the server Account (auth_gate_bloc_test); the demo-state role sync is dropped |
| holds every route on the boot screen until the session resolves | MAPPED | modules/auth/session_test.dart: same name |
| signed-in members skip the welcome and login screens | MAPPED | modules/auth/session_test.dart: same name |
| signed-out members only reach the public screens | MAPPED | modules/auth/session_test.dart: same name |

## stories_test.dart (15 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| upload sends multipart media and caption with a long timeout | MAPPED | modules/stories/stories_repository_test.dart: upload sends multipart media and caption with the upload timeout |
| an empty caption sends no caption field | MAPPED | modules/stories/stories_repository_test.dart: same name |
| ApiUpload.file streams from disk and detects the type | MAPPED | modules/stories/stories_repository_test.dart: a picked file streams from disk and its type is detected |
| feed passes the cursor, reactions and comments use the right verbs | MAPPED | modules/stories/stories_repository_test.dart: feed passes the cursor; view, reaction, comment, delete and report use the right verbs |
| reaction set matches the backend allow-list | MAPPED | modules/stories/stories_repository_test.dart: same name |
| groups other authors, puts followed first and keeps own separate | MAPPED | modules/stories/stories_rail_bloc_test.dart: same name |
| a refused feed still shows the own stories with a profile hint | MAPPED | modules/stories/stories_rail_bloc_test.dart: same name |
| react updates the story and reverts on failure | MAPPED | modules/stories/viewer_bloc_test.dart: react updates the story and a refused reaction reverts |
| loads, posts with a retry-safe key, replies and deletes | MAPPED | modules/stories/comments_bloc_test.dart: same name |
| shows the body validation message from the server | MAPPED | modules/stories/comments_bloc_test.dart: same name |
| renders active members, stories, profile and honest empty states | MAPPED | modules/home/home_page_test.dart: boy: renders members, stories, profile and honest placeholder cards |
| shows error states for members and stories | MAPPED | modules/home/home_page_test.dart: shows error states for members and stories with Retry |
| Connect on an active member places a call by profile key | MAPPED | modules/home/home_page_test.dart: same name |
| girls send interest to an active boy | MAPPED | modules/home/home_page_test.dart: girl: sends interest to an active boy |
| opens a story, reacts and closes | MAPPED | modules/stories/stories_flow_test.dart and modules/stories/story_viewer_page_test.dart: same name |

## validators_test.dart (6 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| Indian phone validation: accepts ten digits starting from 6 to 9 | MAPPED | core/validation/validators_test.dart: same name |
| Indian phone validation: rejects incorrect length and invalid prefix | MAPPED | core/validation/validators_test.dart: same name |
| profile validation: accepts names with letters, spaces, apostrophe and hyphen | MAPPED | core/validation/validators_test.dart: same name |
| profile validation: rejects punctuation-only names | MAPPED | core/validation/validators_test.dart: same name |
| profile validation: calculates age before and after birthday | MAPPED | core/validation/validators_test.dart: same name |
| profile validation: requires adult age and supports quarter rupee amounts | PARTIAL | core/validation/validators_test.dart: requires adult age and a plausible year (adult-age rule covered; the quarter-rupee amount part has no test; the withdraw amount pattern is tested in modules/earnings/earnings_module_test.dart) |

## wallet_purchase_test.dart (26 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| the compile-time lock defaults to off | MAPPED | core/config/app_env_test.dart: only the literal true unlocks Razorpay checkout; defaults apply when .env is not loaded |
| lock off: no order request and no Checkout though server enabled | MAPPED | modules/wallet/wallet_module_test.dart: disabled checkout sends no order and never opens provider or billing; wallet_page_test: shows neutral copy when the checkout lock is off |
| payments info parses platform and unavailable_reason | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| wallet exposes the server balance and payments mode | MAPPED | modules/wallet/wallet_page_test.dart: shows the server balance, packs and history and starts Checkout; wallet_module_test: wallet and order requests retain paging and server response values |
| order creation sends a uuid idempotency key and opens Checkout | PARTIAL | modules/wallet/wallet_page_test.dart: shows the server balance... and starts Checkout (POST /wallet/orders and gateway open with order_id/key asserted; the uuid idempotency key is not) |
| success verifies on the server and updates the balance | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| 202 processing polls the order until it is paid | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| a payment that never settles ends as pending, not failed | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| network loss during verify falls back to polling the order | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| signature mismatch (422) fails without polling | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| dismissing Checkout records a cancelled failure and is retryable | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| a pending purchase drops its idempotency key | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| a failed payment drops its idempotency key | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| an external wallet result drops its idempotency key | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| a replayed $status order with no checkout refreshes the wallet and does not open Checkout | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| an order with an empty checkout key is not opened | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| a failed payment is reported with its code and description | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| external wallet selection is reported as a failure | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| payments disabled (503) surfaces the unavailable state | PARTIAL | modules/wallet/wallet_page_test.dart: shows the unavailable state when the server has payments off (enabled:false payload; a 503 answer is not tested) |
| 403 platform_disabled is unavailable with neutral copy | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| 403 with another reason keeps the server message | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| android sends the alternative billing token with the order | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| ${result.runtimeType} creates no order and opens no Checkout | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| the default alternative billing is unavailable | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| a second purchase cannot start while one is in progress | MAPPED | Closed 2026-12-02 (MOB-014): test/modules/wallet/{wallet_purchase_test,wallet_page_test}.dart, same or equivalent name |
| transactions paginate with Load more | PARTIAL | modules/wallet/wallet_module_test.dart: wallet and order requests retain paging (orders page/per_page only; the Load more UI and transactions paging are not tested) |

## widget_components_test.dart (2 tests)

| Old test | Status | New test (file: name) / reason |
| --- | --- | --- |
| shared card and profile avatar render with accessible content | MAPPED | core/shared/shared_widgets_test.dart: shared card and member avatar render with accessible content (widget renamed) |
| gradient button exposes its label and responds to taps | MAPPED | core/shared/shared_widgets_test.dart: same name |

## Gaps

Status 2026-12-02: all 44 rows below were closed by new tests (MOB-014; wallet/earnings +66 tests, chat/discovery +22 tests, no product defects found). The list is kept as the record of what was missing at the first mapping.

At the first mapping, 44 old tests had no equivalent in the new suite. The code they covered mostly still exists, so these are missing tests, not removed features.

| Old file | Old test | Note |
| --- | --- | --- |
| chat_test.dart | polls every 4 seconds only while active and appends new messages | No test touches ThreadBloc pollInterval (lib/modules/chat/thread/presentation/bloc/thread_bloc.dart, chatPollInterval = 4 s) |
| chat_test.dart | keeps polling on the interval until paused | Same as above: no poll test |
| chat_test.dart | surfaces the contact-details rejection and keeps the draft | No test for the contact-details rejection or draft retention |
| chat_test.dart | conversation list renders server data, search and unread | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | conversation list shows the empty state | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | conversation list shows the error state | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | thread shows messages, read receipts and the low-message warning | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | thread shows the purchase prompt, top-up CTA and send errors | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | thread shows an error state with retry | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | polling pauses while the app is in the background | No chat page test exists (test/modules/chat has only chat_repository_test and thread_bloc_test) |
| chat_test.dart | sending shows the server rejection under the field | No chat page test; bloc level only checks failure.serverMessage (thread_bloc_test: server insufficient balance rejects...) |
| discovery_test.dart | explore renders server profiles and filters | No page test for ExplorePage (lib/modules/discovery/explore/presentation/pages/explore_page.dart) |
| discovery_test.dart | discover shows the deck and sends a like | No test for DiscoverPage |
| discovery_test.dart | profile detail shows server data and call buttons | No MemberProfilePage test; modules/discovery/member_profile_bloc_test.dart covers load and like only |
| discovery_test.dart | profile detail shows an error when the profile is gone | No MemberProfilePage test |
| earnings_test.dart | rupee formatting handles whole, fractional, negative and missing | No rupee-format test under modules/earnings or core |
| earnings_test.dart | no payout account yields null | No test for the absent payout account |
| earnings_test.dart | a non-host gets a 403 error | No test for the non-host 403 on earnings |
| earnings_test.dart | loads more transactions without losing the first page | No earnings bloc/list paging test |
| earnings_test.dart | renders server earnings, activity, payout account and withdrawals | No EarningsPage test (lib/modules/earnings/earnings/presentation/pages/earnings_page.dart) |
| earnings_test.dart | shows the non-host state on 403 | No EarningsPage test |
| earnings_test.dart | shows an error state with retry | No EarningsPage test |
| earnings_test.dart | blocked withdrawals explain why and disable the button | No WithdrawPage test; only blockingReasons parsing is covered (earnings_module_test: server eligibility and masked payout data are retained) |
| earnings_test.dart | saving a payout account shows server field errors | No PayoutAccountPage test; no field-error test |
| wallet_purchase_test.dart | payments info parses platform and unavailable_reason | wallet_module_test parses payments.enabled only; no test for platform or unavailable_reason |
| wallet_purchase_test.dart | success verifies on the server and updates the balance | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: verify call |
| wallet_purchase_test.dart | 202 processing polls the order until it is paid | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: 202 polling |
| wallet_purchase_test.dart | a payment that never settles ends as pending, not failed | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: pending end state |
| wallet_purchase_test.dart | network loss during verify falls back to polling the order | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: verify fallback polling |
| wallet_purchase_test.dart | signature mismatch (422) fails without polling | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: 422 signature failure |
| wallet_purchase_test.dart | dismissing Checkout records a cancelled failure and is retryable | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: cancel/dismiss failure |
| wallet_purchase_test.dart | a pending purchase drops its idempotency key | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: key drop on pending |
| wallet_purchase_test.dart | a failed payment drops its idempotency key | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: key drop on failure |
| wallet_purchase_test.dart | an external wallet result drops its idempotency key | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: key drop on external wallet |
| wallet_purchase_test.dart | a replayed $status order with no checkout refreshes the wallet and does not open Checkout | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: replayed order |
| wallet_purchase_test.dart | an order with an empty checkout key is not opened | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: empty checkout key |
| wallet_purchase_test.dart | a failed payment is reported with its code and description | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: failure report |
| wallet_purchase_test.dart | external wallet selection is reported as a failure | PurchaseBloc logic exists (lib/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart) but no test covers: external wallet failure |
| wallet_purchase_test.dart | 403 platform_disabled is unavailable with neutral copy | No test for the 403 platform_disabled answer |
| wallet_purchase_test.dart | 403 with another reason keeps the server message | No wallet-specific test (generic 403 handling is in core/api/dio_api_client_test.dart: a 403 gate reports AccessGated and keeps the token) |
| wallet_purchase_test.dart | android sends the alternative billing token with the order | No test for the alternative billing token (wallet_page_test runs as ios) |
| wallet_purchase_test.dart | ${result.runtimeType} creates no order and opens no Checkout | No test for Play Billing / unavailable billing results creating no order |
| wallet_purchase_test.dart | the default alternative billing is unavailable | No test for the default AlternativeBillingChoice |
| wallet_purchase_test.dart | a second purchase cannot start while one is in progress | No PurchaseBloc test for the in-progress guard |
