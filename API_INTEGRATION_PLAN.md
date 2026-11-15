# API integration plan

The current app remains static. Before backend work, agree Laravel 12 contracts for authentication/OTP, profile, discovery, interests, matches, chat, stories, call sessions/billing, notifications, wallet ledger and withdrawal review. Do not infer schemas from the prototype.

Replace local repository implementations behind typed contracts and map transport DTOs to immutable presentation/domain models. Keep API credentials out of the app; authenticate through a reviewed backend flow, authorize every role-sensitive action and transaction server-side, and treat displayed balances as untrusted. Use an auditable server ledger and payment-provider verification for purchases/withdrawals. Add offline/loading/error/conflict states and contract tests before enabling remote behavior. Push notifications and real-time messaging/calls require separate consent, privacy, security and platform-permission design.
