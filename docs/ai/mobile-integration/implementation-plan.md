# Implementation plan — LUVZY app migration to AGENTS.md rules (architect plan, lead-approved 2026-12-01)

**2026-12-02 owner correction:** The app remains English-only. All six-language, ARB parity, locale-switching and language-persistence requirements below are superseded by decision D7 and the updated `luvzy-app/AGENTS.md`. Preserve the rest of the approved Bloc/GetIt/Dio/module architecture and existing functionality. Use the existing English catalogue for a single-writer typed English conversion; do not generate translations.

Authoritative rules: `luvzy-app/AGENTS.md`. Branch: `luvzy-app` `feature/mobile-bloc-migration` (no commits without owner approval).
Pinned SDK: `~/development/flutter-3.32.8/flutter/bin/{flutter,dart}`.

## Lead decisions on open points
(a) dark theme only (`themeMode: dark`, AppColors dark instance). (b) remove local-only `discoverable`/`quiet` toggles. (c) remove Lounge/LivePreview demo. (d) ARB fragments per module + merge script. (e) NO bloc_test/mocktail: plain bloc tests with `emitsInOrder` + `fake_async`. (f) no automatic retries (as today). (g) Batch A (Riverpod) only as reference: `backups/app-riverpod-*`. (h) `.env` replaces `--dart-define`; `LUVZY_RAZORPAY_CHECKOUT` only literal `true` enables, default off.
Confirmed: legal slugs `terms-of-service`, `privacy-policy`, `community-guidelines`, `faq` (`GET /documents/{slug}`, public); Host Terms acceptance `POST /host-terms/acceptance {version, accepted:true}` (host terms text = `terms-of-service` document).

## 1. Target tree
```
lib/main.dart              guarded dotenv.load, initDependencyInjection(), AppLocale.load, runApp(LuvzyApp)
lib/app.dart               MaterialApp.router: AppTheme.dark (Quicksand), l10n delegates + 6 locales, locale from AppLanguageBloc,
                           MultiBlocProvider(root providers from modules), RepositoryProvider<MediaAuth>, builder chains AppModule.wrapApp
lib/injection_container.dart  sl = GetIt.instance; core singletons; for (m in appModules) m.register(sl)
lib/modules/modules.dart   const appModules = [Auth, Legal, Profile, Discovery, Chat, Calls, Stories, Home, Wallet, Earnings,
                           HostPlans, Spotlight, Notifications, Safety, Support, Settings, Shell]
lib/core/composition/app_module.dart   abstract AppModule { register(GetIt); routes(); shellRoutes(); rootProviders(); wrapApp(child); redirect(ctx,state) }
lib/core/config/app_env.dart           typed .env reader; defaults when dotenv not loaded (tests)
lib/core/api/{api_support,dio_api_client,api_exception,api_upload,session_signal,media_auth,api_logger}.dart
lib/core/errors/failure.dart           Failure{FailureKind, code, reason, serverMessage, fieldErrors, requiredCoins, balance} (Equatable)
lib/core/storage/{secure_storage_service,token_store}.dart   token key MUST stay `luvzy_customer_api_token`; storage options unchanged
lib/core/realtime/{reverb_client,realtime_hub,realtime_resource}.dart
lib/core/localization/{l10n,app_locale,app_languages,failure_messages}.dart
lib/core/navigation/{app_routes,app_navigator}.dart   ALL paths defined once in F0; navigator aggregates modules (no feature imports)
lib/core/utils/{json_read,uuid}.dart, lib/core/validation/ (enum results)
lib/shared/style/{palette,app_colors,text_styles,app_theme,app_dimens}.dart
lib/shared/widgets/{app_toast,auth_network_image,auth_video_source,gradient_button,app_card,app_header_base,empty_state,error_note,skeletons,document_body}.dart
lib/l10n/app_<en|ml|hi|ta|kn|te>.arb (merged output), lib/l10n/fragments/<module>/app_<lang>.arb (edited), generated files
tool/l10n/{import_catalogue,merge_arb,check_arb}.dart, tool/check_rules.sh
```
Modules: `lib/modules/<m>/{data,domain}`, `<m>_module.dart`, screens `<screen>/presentation/{bloc,pages,widgets}`.
- auth: welcome, login, otp (incl. phone-link), register, setup, verification_pending, gate (app-scoped AuthGateBloc + gate_redirect.dart)
- legal: document (terms/privacy/guidelines), host_terms (accept page = gate target)
- profile: my_profile, edit_profile (photo upload + review status); exports GetMyProfile, SetPresence
- discovery: discover, explore (filters + online/mutual scopes), member_profile (like/interest/follow/block/report/message/call), likes (liked-you + favourites), matches
- chat: chats, thread (send/read/paid extensions/chat-scope block+unblock); exports OpenConversation, GetChatUnreadCount
- calls: calls (list/history/hide), live_call, incoming (IncomingCallHost via wrapApp; app-scoped ActiveCallBloc); RtcEngineGateway, CallBackgroundService (channel `luvzy/call_service` unchanged), CallPermissions
- stories: viewer, comments, create, mine
- home: home (active profiles, stories rail, wallet/earnings card)
- wallet: wallet (balance, packages, transactions, `GET /wallet/orders` history), purchase (Razorpay behind AppEnv flag; alternative-billing seam kept)
- earnings: earnings, withdraw, payout_account; host_plans: plans; spotlight: spotlight
- notifications: inbox; exports SetNotificationsEnabled, GetUnreadNotificationCount
- safety: blocked (all + chat scope), report sheets, delete_account
- support: help (FAQ from /documents/faq), requests, new_request, thread
- settings: settings (links, notifications toggle → PATCH /notification-preferences, presence toggle → PATCH /home/presence, sign out), app_language
- shell: bottom nav + header (balance, unread, presence) via ShellBloc using other modules' use cases

## 2. Core spec
- DioApiClient(TokenStore, AppEnv): baseUrl ApiSupport.apiBase (`$base/api/mobile/v1`), responseType plain (client decodes JSON; unreadable 2xx = error; non-map JSON → {'data': x}), ListFormat.multi, validateStatus all, Accept JSON. Whole-request 20 s deadline via `.timeout` + CancelToken; per-call override for uploads. Interceptors: release HTTPS guard (no network) → X-Client-Platform (defaultTargetPlatform) + JSON content-type only with body → auth (missing token ⇒ ApiException unauthenticated 401, NO signal) → debug-only redacting logger. 401 on authed request: clear token once, emit SessionExpired(code, serverMessage) on `sessionSignals` (dedupe until new token). 403 with code verification_pending/host_terms_required: emit AccessGated, keep token. No retries; multipart never retried. ApiErrorKind {network, timeout, tls, insecureConnection, unauthenticated, forbidden, notFound, conflict, validation, rateLimited, unavailable, server, badResponse, unknown} + serverMessage as received + fieldErrors + code/reason + requiredCoins/balance. No English. Methods get/post/put/patch/delete({query, body, auth, timeout}), postMultipart, postForm(absoluteUrl) for broadcasting auth. Repeated query keys allowed, nulls dropped; multipart streams from disk with length.
- Failures → page shows `l10n.failureMessage(f)`: non-empty serverMessage as received, else kind → `errors.*` key (port of `_defaultMessage`).
- Auth state: `modules/auth` only. AuthRepositoryImpl maps sessionSignals → SessionEvent {expired(notice?), verificationPending, hostTermsRequired}; keeps notice-suppression rule (old session_controller.dart:131-150); bootstrap keeps token offline; logout clears token in finally. onSessionStarted/onSessionEnded callbacks wired in injection_container → RealtimeHub.start/stop + ActiveCallBloc incoming poll. AuthGateBloc (lazy singleton, root provider) states Checking / SignedOut(notice) / Active(account) / VerificationPending(account) / HostTermsRequired(account, currentVersion). Router redirect = pure `gateRedirect(state, location)`:
  Checking→/boot; SignedOut→welcome, login, register, legal, app language; Pending→verification_pending, support, delete account, legal, app language; HostTerms→host_terms, earnings, withdraw, payout, support, delete account, legal, app language; Active→all but auth pages. Root BlocListener<AuthGateBloc> calls router.refresh() on gate change + AppToast notice.
- Realtime: ReverbClient via `IOWebSocketChannel.connect('$scheme://$host:$port/app/$key?protocol=7&client=dart&version=1.0', headers: {'Origin': AppEnv.reverbOrigin})`; connection_established (socket_id, activity_timeout), ping/pong, idle ping; subscribe: postForm(`$base/api/broadcasting/auth`, {socket_id, channel_name:'private-…'}) → pusher:subscribe{auth, channel}; errors 4000-4099 stop, 4100-4199 backoff, 4200-4299 reconnect; backoff 1→30 s jitter; stop on token clear; event data is a JSON string with `resources`. RealtimeHub.start(userId, role): `App.Models.User.{id}` always, `App.Members.{role}` only when gate Active; channel-auth 403 non-fatal. `updates` (debounced 300 ms Set<RealtimeResource>) + `reconnected`. Repositories expose watchChanges() (filtered); blocs subscribe on Started, add RefreshRequested, cancel on close. Polling fallbacks unchanged. Resource → bloc map: chat→Chats/Thread/Shell; calls→Calls/ActiveCall; wallet→Wallet/Shell/Home; earnings→Earnings/Home; notifications→Inbox/Shell; account→AuthGate; profile→MyProfile/Shell; home/explore/profiles/favorites/likes/presence→Home/Discover/Explore/Likes/Matches; stories→Home/Stories; spotlight→Spotlight; safety→Blocked; support→Support.
- Media: mappers call ApiSupport.resolveMediaUrl (re-root `/api/` URLs); MediaAuth.headersFor(url) bearer only when same scheme+host+port as API.
- `.env.example` (committed; `.env` gitignored, declared asset): LUVZY_API_BASE_URL=http://10.0.2.2:8002, REVERB_APP_KEY=, REVERB_HOST=, REVERB_PORT=443, REVERB_SCHEME=https, REVERB_ORIGIN=, LUVZY_RAZORPAY_CHECKOUT=false, API_LOG=off. Update tool/build_android_release.sh (require .env with https + wss).

## 3. Packages (F0 only)
Add: flutter_bloc 9.1.1, equatable 2.0.7, get_it 8.0.3, dio 5.x (resolve with locked `web` 1.1.1), flutter_dotenv 5.2.1, web_socket_channel 3.0.3. Dev: none new (fake_async already locked). Keep go_router 15.1.2, intl, flutter_secure_storage, image_picker, camera, video_player, razorpay_flutter 1.4.7, agora_rtc_engine 6.6.4, permission_handler 12.0.1. Remove in Z: flutter_riverpod, shared_preferences, `assets/video/` declaration. Fonts: Quicksand Light/Regular/Medium/Bold (+ SemiBold if available) from Mimo-Mobile/assets/fonts + OFL licence registered with LicenseRegistry. `flutter: generate: true`; l10n.yaml (arb-dir/output-dir lib/l10n, nullable-getter: false). Direct `package:provider` imports forbidden.

## 4. Batches (strictly disjoint ownership; next wave starts when previous is green)
- F0 foundation (1 agent): pubspec*, l10n.yaml, .env.example, .gitignore, analysis_options.yaml, assets/fonts/**, lib/main.dart, lib/app.dart, lib/injection_container.dart, lib/modules/modules.dart, lib/core/** NEW files only (old core/{network,text,widgets,constants,config/demo_config,security,navigation/app_navigation,errors/app_failure} untouched), lib/shared/**, lib/l10n/** (merge output + fragments/core), lib/modules/settings/{data,domain} (language parts), lib/modules/settings/app_language/**, tool/l10n/**, tool/check_rules.sh, test/core/**, test/fakes/core/**, test/helpers/pump_app.dart, test/l10n/arb_parity_test.dart. Creates stub `<m>_module.dart` for every module (+ minimal shell). import_catalogue converts english.g.dart (759 keys, 5 plurals) into per-module fragments with all 6 languages drafted. main.dart switches to new app; old features stay compiling and old tests pass.
- Wave 1 (parallel): W1a modules/{auth,legal}; W1b modules/{safety,notifications,support}; W1c modules/calls (Kotlin service + channel unchanged). Each also owns its fragments, test/modules/<m>/**, test/fakes/<m>/**.
- Wave 2: W2a modules/{profile,discovery,chat}; W2b modules/stories; W2c modules/{wallet,earnings,host_plans,spotlight}.
- Wave 3: W3a modules/{home,shell}; W3b modules/settings/settings/** + remaining settings data/domain, integration_test/**.
- Z cutover (1 agent): delete lib/features/**, lib/app/**, old core files, old test/*.dart + test/support/**, assets/video; remove Riverpod + shared_preferences; write docs/l10n-review.md; full check.
Cross-module: inject only use cases/entities of own modules or earlier-wave modules; navigation via AppRoutes + route args from F0; DI/routes/root providers/wrappers only via own AppModule; packages only via F0 (ask lead). ARB: edit only fragments, then `dart run tool/l10n/merge_arb.dart && flutter gen-l10n`.

## 5. Tests
Fakes in test/fakes/<module>/ (fake Dio HttpClientAdapter recording requests, FakeTokenStore, fake WebSocketChannel, FakeRealtimeHub, fake repos/use cases). Bloc tests: emitsInOrder + fake_async for timers. Widget tests via pumpApp (l10n delegates, dark theme, MediaAuth, GetIt reset); key screens once under Locale('ml'). Port 1:1, each batch reports old→new test names: customer_api(17)+image_auth(2)+validators(6)+widget_components(2)→F0; session(9)→W1a; safety(31)+notifications_retry(5)→W1b; call_controller(44)+call_live(28)+call_history(7)→W1c; chat(18)+discovery(17)+profile(16)→W2a; stories(15)→W2b; wallet_purchase(26)+earnings(14)→W2c; screens(5)→W3a; demo_state(4)→language persistence; integration_test→W3b. Plus new: ReverbClient, hub, gates, host-terms accept, parity screens, ARB parity, rules script. Target ≥277 ported scenarios + new, all green.

## 6. Acceptance
Per batch: only owned paths changed; dart format clean; flutter analyze 0 errors/0 warnings (besides known pre-Z assets/video); merge+gen-l10n leaves no diff; check_arb passes; own + remaining old tests pass; old→new test map; real API, no demo; realtime subscriptions per map; no English in failures.
Global after Z: tool/check_rules.sh exit 0 (forbidden imports riverpod/provider/http/shared_preferences, HttpClient(, SnackBar/ScaffoldMessenger, Cubit/ChangeNotifier/ValueNotifier, custom copyWith declarations, Dio( outside dio_api_client, Mock/Fake/Demo identifiers in lib, hardcoded UI text patterns, English in bloc/data/domain; `// l10n-ignore` only for the wordmark); six ARB key sets equal; flutter test ≥ baseline; flutter build apk --debug.
Device checks (ui-verifier, needs emulator/phone): OTP login + demo notice, revoked token → welcome + notice, pending girl → verification page, host-terms → accept → home, website chat → app refresh ~1 s (socket) / polling interval (no socket), calls both ways incl. background + exhaustion, language persists, upgrade keeps sign-in.

## 7. Risks / owner items
- Ops: Reverb checks Origin; add the app origin host (e.g. API host) to REVERB_ALLOWED_ORIGINS and set REVERB_ORIGIN in .env (no `*`).
- App unusable between F0 and Wave 3 on the branch; calls regressions (port all 79 call tests first; device test); timeout semantics; router refresh on gate change; ~6,250 machine translations need native review, ml/ta overflow; release needs https/wss; secure storage options unchanged so upgrades keep sign-in.
