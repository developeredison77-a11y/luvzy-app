# Architecture

Feature-first Flutter app with a small MVVM structure. `DemoController` owns immutable domain `DemoState`, exposes typed user actions through Riverpod, and persists prototype data through `LocalDemoRepository` (`SharedPreferences` behind `LocalDemoDataSource`). Screens depend on state/controller and route contracts, not on the persistence implementation. Replacing the local repository with a Laravel-backed implementation can preserve presentation contracts; no endpoints or response schemas are assumed.

- `app/`: router, shell, theme, startup.
- `core/`: design tokens, app config, typed failures, navigation helpers, local-data security policy, locale config, form validators and reusable controls.
- `features/auth`, `discovery`, `stories`, `chat`, `calls`, `wallet`, `profile`, `settings`: screens and feature widgets; static fixture/repository sources remain local.
- `assets/`: exact prototype embedded brand/media and locally bundled source photos.
- `test/`, `integration_test/`: validators, state and critical journey checks.

State is immutable and account role is explicit. Boy and girl demo permissions are enforced in controller actions and UI. Calling balance and fictional earned reward balance are separate values. Wallet purchases only alter demo calling coins; withdrawals only create a local pending request against earned reward funds. Neither represents authorization or a transaction.

Sensitive-data scope is intentionally low: no credentials, real OTP, external communications or real payment/bank inputs. Phone contact stays in memory and is excluded from persisted JSON; local profile/chat data is persisted in app preferences, which are not encrypted storage. Do not enter real sensitive information. Keep Android/iOS permissions limited to user-triggered image/video/camera actions. Validate permissions and package updates before production integration.
