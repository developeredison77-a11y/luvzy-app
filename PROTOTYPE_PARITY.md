# Prototype parity inventory

Source: `/Users/edisonkpaul/Downloads/LUVZY_Mobile_Prototype_v23.html` (read only; 1,410 lines, 4,094,283 bytes). Prototype declares `data-platform="mobile"`. It contains two inline CSS blocks, 25 SVG symbols, five keyframe animation names, extensive responsive and reduced-motion media queries, embedded LUVZY logo and welcome media, 8 external Unsplash portrait IDs, and no linked font files. CSS names Inter first but falls back to system sans-serif. The portrait references are overridden by 8 embedded `offlinePortraits` assets at runtime, all extracted locally. Fifteen unique story photo IDs are bundled using the prototype's Unsplash crop/query parameters. The prototype's profile 7 external portrait URL returned HTTP 404, but its embedded portrait overrides it, so no runtime portrait is missing. All referenced assets used in mobile UI are accounted for; no source edits or linked local asset files exist beside the HTML.

## Routes found in the page registry

| Route | Screen / behavior | Account/access rules |
|---|---|---|
| `welcome` | Mobile landing/onboarding, welcome video/poster, join and sign-in | Guest |
| `login` | Phone sign-in form, validation, simulated verification | Guest |
| `register` | Name, phone, DOB/18+, city, gender, consent validation | Guest |
| `otp` | 6 digit simulated OTP entry, paste, resend, verify | Guest; never sends SMS |
| `setup` | Profile bio/interests setup and skip | Auth demo |
| `home` | Role-specific home, stories, activity cards, availability, post/live/story controls | Signed in; girl/boy home differs |
| `discover` | Profile card/swipe, pass/like or interest | Girl can send interest to selected boys; boy can like/pass available girls |
| `explore` | Profile grid, text search, city and interest filters | Signed in |
| `detail` | Fictional profile detail, like/pass/call/safety actions | Girl can send/revert interest only to selected boys; no outgoing call |
| `likes` | Liked profiles and simulated matches | Signed in |
| `matches` | Match list, start sample chat | Signed in |
| `chats` | Conversation list | Signed in; local-only messages |
| `thread` | Local conversation compose/send, profile and call action | Girl sees profile action instead of call |
| `calls` | Active demo members, call records/details, filters, lounge, random call | Boy can preview calls; girl sees active boys and cannot call |
| `lounge` | Active/video lounge, preview | Girl sees active boys; live/call controls removed |
| `earnings` | Sample reward stats, charts/history, eligibility and withdrawal | Local-only simulation; adult, >=₹500, one pending request, quarter rupee increments; no real transfer |
| `premium` | Calling coin balance, packs, confirmation, top-up history, low-balance preview | Boy wallet; purchased coins cannot be withdrawn; no payment |
| `notifications` | Sample notifications, mark read | Signed in |
| `profile` | My profile, links to edit/settings/safety/help, sign-out/delete | Signed in |
| `edit` | Edit name, DOB, city, bio, interests | Signed in |
| `settings` | Discoverability, notifications, online, quiet settings; sign-out/delete | Signed in; online/status primarily girl-facing |
| `safety` | Consent, report/block guidance, privacy controls | Signed in |
| `help` | FAQ accordion about fictional/static service | Signed in |
| `landing` | Desktop-specific landing page (excluded by mobile platform default) | Guest; inventory retained |

## Global UI and interaction inventory

- Five bottom tabs: Home, Discover, Calls, Chats, Earnings; header has LUVZY logo, notification badge, role-specific status/wallet and avatar. Mobile hides footer. Bottom navigation remains during authenticated detail/subscreens.
- Guest gating redirects protected routes to welcome; login/register forms have inline field errors; date of birth checks date validity and age 18–110; phone is exactly 10 digits starting 6–9; gender and terms required; OTP is explicitly simulated.
- Available profiles depend on account gender; boy sees profile IDs 1,2,4,6,8 and girl sees 3,5,7. Girl interest can be toggled/withdrawn; girl cannot call. Boy calls have consent modal, rates, balance guard, camera permission preview, controls, elapsed billing, quick demo top-up, low balance and auto-end. No remote call exists.
- Likes, passes, matches, messages, blocked/reported, settings, notification read state, profile, wallet and withdrawal requests are saved in browser localStorage in prototype. Flutter phase uses local fixture repositories and app-local persistence where implemented; no server calls.
- Story system includes own story add/remove/upload (JPG/PNG/WebP <=1.5 MB, MP4/WebM <=35 MB), viewer timers (image 6.5s/video 10s), pause/resume, next/previous, reactions, comments/replies/likes, share preview, mute, view state and comment sheet. User-uploaded media is local/browser-only.
- Feed includes story, posts, live camera preview, daily progress/streak/XP, gallery and shortcuts. Actions that mention publishing/live/earnings remain simulation labels.
- Wallet pack values ₹20/100, ₹50/300, ₹100/700, ₹200/1600 coins. Call rate, per-minute precharge, advance-minute test, insufficient coins and end-on-next-minute behavior are in source.
- Withdrawal checks 18+, minimum ₹500 available reward value, no pending request; methods are demo bank/UPI labels with explicit acknowledgement not to enter real credentials. Reserve amount in ₹0.25 increments. Pending withdrawal requests reduce available fictional reward balance.
- Overlays include match modal, call consent/details/report/block, delete confirmation, coin pack confirmation, withdrawal form, story viewer and comments, post/live previews, FAQ, notifications and snackbars. Route transitions show 550 ms skeleton state; reduced-motion preference respected.

## Responsive and design reference

Dark navy background `#090B18`, surfaces `#141A30/#1A2140/#22274A`, text `#F8FAFC`, muted `#A9B4CE`, violet `#7C3AED`, violet accent `#A855F7`, pink `#EA68C9`, 22 px base radii and 24/70 px black shadow. Preserve high-contrast violet glow, full-bleed media cards, compact mobile header and fixed bottom tabs with safe-area inset. Prototype uses CSS responsive breakpoints and viewport-fit cover. Flutter uses safe areas, keyboard insets, scrollable forms and adaptive card grids.

## Parity status

Initial inventory complete from page registry, account filters, handlers, route renderers, story/wallet/withdrawal/call code. Inventory has 24 registered routes including the desktop-only landing route; 23 apply to the prototype's mobile mode.

### Flutter implementation mapping

| Source area | Flutter implementation |
|---|---|
| Guest welcome, local video, login/register, validation, OTP and setup | `features/auth/presentation/screens/auth_screens.dart` |
| Five mobile tabs, role-sensitive header/wallet/status | `app/router/app_shell.dart`, `app/widgets/lvz_header.dart` |
| Role-specific home, active profiles, posts, stories, local camera preview | `features/stories/presentation/screens/home_screen.dart` |
| Swipe, filters, likes, matches, profile detail and safety actions | `features/discovery/presentation/screens/discovery_screens.dart` |
| Chats and fictional local reply simulation | `features/chat/presentation/screens/chat_screens.dart` |
| Active profiles, history filters/removal, call meter and camera/live preview | `features/calls/presentation/screens/calls_screen.dart` |
| Sample wallet packs, top-ups, rewards and withdrawal eligibility/request | `features/wallet/presentation/screens/wallet_screens.dart` |
| Profile editing, settings, safety and FAQ | `features/profile/presentation/screens/profile_screens.dart`, `features/settings/presentation/screens/settings_screens.dart` |
| Immutable state, role permissions, local fixtures and preferences | `features/profile/presentation/state/`, `features/discovery/domain/entities/person.dart`, `features/profile/data/` |

### Screenshot evidence

The source welcome page and Flutter welcome page were captured in Chrome at a 390×844 CSS-pixel viewport. The screen was aligned to the source header, welcome kicker, media-card bounds, headline/copy, CTA and sign-in/footer placement. Captures: `artifacts/parity/welcome-prototype-390x844.png` and `artifacts/parity/welcome-flutter-390x844.png`. Flutter Web was used only to compare responsive widget geometry; this is not an Android/iOS device screenshot. Other routes and sizes do not yet have pixel-diff evidence.

### Known differences / pending evidence

- Native Material icons approximate the prototype's 25 inline SVG line icons; exact custom SVG widget support is not included.
- The prototype names Inter but does not load a font file. Flutter uses its native system sans-serif (Roboto on Android, San Francisco on iOS) rather than downloading or inventing a font asset.
- Flutter uses Material icons where the prototype has 25 inline SVG line icons. Welcome layout and copy were compared at 390×844; icon silhouettes, animation timing and video frame differ by platform/runtime.
- Uploaded posts/stories and story reactions/comments are session-local in this implementation; core profile, preferences, chat, role, likes, matches, wallet and withdrawal state use local preferences.
- The desktop-only `landing` page is excluded, matching the source's mobile platform setting.
- Prototype route skeleton shimmer timing, remaining screen pixel comparisons and exact CSS animation curves are not yet verified.
- Android app targets API 23+ because the pinned camera plugin requires it. Release APK permission inspection confirms only camera access plus AndroidX's internal non-exported receiver permission; camera hardware is optional. Camera permission behavior, device-size overflow and smoothness profiling remain unverified because no Android device/emulator is attached. iOS is blocked by missing Xcode/CocoaPods.
- The Flutter integration test is present, but this host's Chrome integration target is unsupported (`Web devices are not supported for integration tests yet`) and no Android target is attached.
- Flutter format/analyze/unit-widget tests and Android debug/release APK builds pass with pinned Flutter 3.32.8; exact output is recorded in `docs/ai/verification.md`.
