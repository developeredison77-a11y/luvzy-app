# LUVZY mobile project rules

These rules apply to the whole project and all future changes. They adopt the MIMO mobile engineering rules
(owner decision, 2026-12-01) with LUVZY's own brand, backend and product scope. Follow the user's explicit
instructions when they override a rule.

## Fonts and visual styling

- Always use Quicksand for application UI. Both light and dark themes must use `Styles.quicksand` as their
  default font family. Use the `Styles.quicksand*` presets or `Styles.quicksandDynamic` from
  `lib/shared/style/text_styles.dart`.
- Use `Palette` (`lib/shared/style/palette.dart`) for shared LUVZY brand colors (purple `#7C3AED`, violet
  `#A855F7`, pink `#EA68C9`, dark background `#090B18`). LUVZY's approved look is the dark theme; respect it.
- For colors that differ between light and dark mode (text, muted text, page background, field fill and
  border), use `AppColors.of(context)` from `lib/shared/style/app_colors.dart` instead of checking brightness
  per widget.
- Keep reusable widgets and text/color styles in `lib/shared/`.
- Show error and other feedback messages as toasts with `AppToast` from `lib/shared/widgets/app_toast.dart`.
  Never use SnackBars anywhere.

## State management

- Use event-driven `Bloc<Event, State>` with `flutter_bloc`. Never create or use Cubit, ChangeNotifier,
  Provider, Riverpod, or another feature state manager.
- Each screen's presentation layer has separate `*_bloc.dart`, `*_event.dart` and `*_state.dart` files under
  `presentation/bloc/`.
- Named, immutable event and state classes with final fields and const constructors where possible; Equatable
  for value equality.
- Explicit state classes for transitions (initial, loading, loaded/success, failure as appropriate). Emit a new
  state instance for each transition. Never use nullable entities, maps or booleans as the whole Bloc state.
- No custom `copyWith` on states, events, entities or models; construct new instances explicitly. Framework
  `copyWith` calls (TextStyle, Dio RequestOptions) are fine.
- BlocBuilder for UI, BlocListener for side effects, BlocConsumer for both. No API calls or feature business
  logic in widgets. Local animation and ephemeral widget controllers may stay in widgets.

## Clean architecture

- Features live in `lib/modules/<module>/` with module-root `data/`, `domain/`; screens sit beside them as
  `<screen>/presentation/`. Example (auth): `lib/modules/auth/data/`, `lib/modules/auth/domain/`,
  `lib/modules/auth/login/presentation/`, `lib/modules/auth/otp/presentation/`.
- `domain/`: entities, abstract repository contracts, use cases. Independent of Flutter UI, Dio, GetIt, data
  implementations and presentation.
- `data/`: models, local/remote data sources, repository implementations; parse and map external data here.
- Flow: page -> Bloc event -> Bloc -> use case -> repository -> data source. Never bypass a layer.
- Reusable infrastructure in `lib/core/`. No cross-module "session", "common" or "shared" feature layer.
- A screen needing another module's operation injects that module's use case (e.g. `SignOut` from
  `modules/auth/domain/usecases/`); never copy it.

## Mock and test data

- When a feature is wired to the real API, delete its mock/demo data in the same change. Never keep a mock and
  a real implementation side by side. LUVZY has no mocked modules: every feature uses the real API.
- Fakes for tests live only under `test/` (e.g. `test/fakes/`), never in `lib/`.

## Dependency injection and navigation

- One GetIt instance `sl` in `lib/injection_container.dart`; register module dependencies in
  `initDependencyInjection()` (each module may expose its own `register<Module>Dependencies(sl)` called from
  there).
- Constructor injection. Blocs as factories; stateless services, data sources, repositories and use cases as
  lazy singletons unless their lifecycle needs another type.
- Resolve Blocs at the routing/composition boundary with `sl<FeatureBloc>()` and provide them with
  BlocProvider; dispatch the initial event there. Never resolve services with GetIt inside domain classes or
  feature logic.
- GoRouter through `AppNavigator`, route paths in `AppRoutes`.

## API access and configuration

- All HTTP goes through `DioApiClient` (`lib/core/api/dio_api_client.dart`). No other Dio instances, `http`,
  `HttpClient` or other API clients. Media (images, video) requests that need the bearer token get their
  headers from the same client/session.
- Inject `DioApiClient` into remote data sources only. It owns auth headers, 401 handling, timeouts, retries,
  `X-Client-Platform`, HTTPS enforcement in release, and production-safe logging.
- Base URL and every endpoint path live in `ApiSupport` (`lib/core/api/api_support.dart`). The LUVZY mobile
  API is `/api/mobile/v1` (backend `routes/api/mobile.php`, contract
  `luvzy-backend/docs/api/mobile-v1.openapi.yaml`). Environment configuration comes from `.env`; placeholders
  are documented in `.env.example`. Never put secrets in `.env` (it ships in the app): only public values
  (API base URL, Reverb public key/host/port/scheme, feature flags such as the Razorpay checkout lock).
- Tokens only in the existing secure storage service. No hardcoded credentials; never copy another app's
  Firebase/signing identities.

## Dependencies, assets, and verification

- Add a package only when the implementation needs it. Remove unused dependency entries and unused asset
  declarations when changing their consumers.
- Format changed Dart files, run analysis and the relevant tests with the pinned SDK
  (`~/development/flutter-3.32.8/flutter/bin` on the owner's macOS 13 Mac). Report remaining errors or
  inherited lint notices accurately.

## English-only text (owner decision, 2026-12-02)

LUVZY supports English only. This section supersedes the six-language rule adopted with the MIMO architecture.

- Do not generate translations, add non-English ARB files, expose language selection or persist an app language
  preference. Remove the in-progress multilingual infrastructure during the controlled migration cutover.
- Reuse the existing English catalogue to preserve approved wording, placeholders and plural branches. The
  migration target is plain, typed English text with no runtime translation lookup, provider or fallback key.
- Blocs and data layers carry failure codes and server messages; pages render readable English. Show Laravel
  validation, legal and notification text as received.
- Keep framework-native localization delegates and `intl` where Material widgets, dates, numbers or INR
  formatting require them. The app locale is fixed to English.
- Existing `context.l10n` calls are migration artifacts; do not add new ones while the English-only cutover is
  in progress. The cutover owner will replace them mechanically after preserving the English source.

## Product scope

- LUVZY mobile = the luvzy-website member features (auth, profile, discovery/explore, likes/interests/matches,
  follow, chat, stories, wallet, host plans/earnings/withdrawals, spotlight, notifications, safety, support,
  legal, account deletion) plus app-only audio/video and random calling (Agora).
- The backend is the single source of truth for business rules, prices, coin costs and permissions. Never
  hardcode them; never trust the client for money.
- Coin purchase stays disabled in the app (server flags + `.env` checkout lock) until the owner enables a
  store-compliant billing path.
