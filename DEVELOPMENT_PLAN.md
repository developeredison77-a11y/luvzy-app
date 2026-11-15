# Development plan

1. Inspect v23 HTML/CSS/JavaScript/assets and document every route, role rule, interaction and dependency.
2. Verify host and select a stable Flutter SDK compatible with Intel macOS 13 and available Android tooling.
3. Establish shared design tokens, router/shell and reusable input, card, modal, toast, avatar and loading components.
4. Implement typed local fixture repository/state, auth, role-sensitive navigation, discovery, stories, chat, calls, wallet/earnings and profile/settings/help flows.
5. Compare representative screens and interactions with the mobile prototype; document only platform-driven deviations.
6. Run formatting, analyzer, unit/widget/integration tests, Android debug/release builds and available device checks. Run iOS checks only with Xcode.

Stages 1–5 are implemented. Formatting, analysis, unit/widget tests and Android debug/release APK builds pass. Android device, iOS, integration runner, multi-size native screenshots, remaining-screen pixel comparisons and animation profiling still need compatible hardware/tooling. Milestones and outcomes are recorded in `docs/ai/`.
