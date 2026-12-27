import '../../../core/navigation/app_routes.dart';
import 'presentation/bloc/auth_gate_state.dart';

/// Pages a signed-out member may open.
const signedOutRoutes = {
  AppRoutes.welcome,
  AppRoutes.login,
  AppRoutes.otp,
  AppRoutes.phoneLink,
  AppRoutes.phoneLinkOtp,
  AppRoutes.register,
  ..._legalRoutes,
};

/// Sign-in pages; a signed-in member never sees them.
const _authRoutes = {
  AppRoutes.boot,
  AppRoutes.welcome,
  AppRoutes.login,
  AppRoutes.otp,
  AppRoutes.phoneLink,
  AppRoutes.phoneLinkOtp,
  AppRoutes.register,
};

const _legalRoutes = {AppRoutes.terms, AppRoutes.privacy, AppRoutes.guidelines};

/// Pages behind every gate: support, account deletion, documents
/// (the backend keeps support and deletion open for a locked account).
const _gatedCommonRoutes = {
  AppRoutes.help,
  AppRoutes.supportRequests,
  AppRoutes.newSupportRequest,
  AppRoutes.deleteAccount,
  AppRoutes.hostTerms,
  ..._legalRoutes,
};

/// Pages a girl waiting for verification may open.
const verificationPendingRoutes = {
  AppRoutes.verificationPending,
  ..._gatedCommonRoutes,
};

/// Pages a deactivated account may open: support (create, list, thread),
/// help and the documents. No deletion and no Host Terms.
const deactivatedRoutes = {
  AppRoutes.accountDeactivated,
  AppRoutes.help,
  AppRoutes.supportRequests,
  AppRoutes.newSupportRequest,
  ..._legalRoutes,
};

/// Pages a member whose verification was removed may open.
const unverifiedRoutes = {AppRoutes.accountUnverified, ..._gatedCommonRoutes};

/// Pages a host who must accept the Host Terms may open: also her earnings,
/// payout account and withdrawals, her notifications inbox and her blocked
/// members (the backend leaves those open; none of them exposes her), and a
/// live call already in progress (the lock never cuts it; the backend refuses
/// starting or answering a new call, so no incoming-call route is listed).
const hostTermsRoutes = {
  ..._gatedCommonRoutes,
  AppRoutes.earnings,
  AppRoutes.withdraw,
  AppRoutes.payoutAccount,
  AppRoutes.notifications,
  AppRoutes.blocked,
  // An ongoing call is never cut by the lock; the call page and its floating
  // window stay reachable.
  AppRoutes.liveCall,
};

/// Where [location] (a path without query) should go for [state], or null
/// to stay. Pure, so the whole table is unit-tested.
String? gateRedirect(AuthGateState state, String location) {
  switch (state) {
    case AuthGateChecking():
      return location == AppRoutes.boot ? null : AppRoutes.boot;
    case AuthGateSignedOut():
      return signedOutRoutes.contains(location) ? null : AppRoutes.welcome;
    case AuthGateVerificationPending():
      return _allowed(verificationPendingRoutes, location)
          ? null
          : AppRoutes.verificationPending;
    case AuthGateDeactivated():
      return _allowed(deactivatedRoutes, location)
          ? null
          : AppRoutes.accountDeactivated;
    case AuthGateVerificationRemoved():
      return _allowed(unverifiedRoutes, location)
          ? null
          : AppRoutes.accountUnverified;
    case AuthGateHostTermsRequired():
      return _allowed(hostTermsRoutes, location) ? null : AppRoutes.hostTerms;
    case AuthGateActive():
      // Right after registration the first-profile step follows.
      if (location == AppRoutes.register) return AppRoutes.setup;
      if (_authRoutes.contains(location) ||
          location == AppRoutes.verificationPending ||
          location == AppRoutes.accountDeactivated ||
          location == AppRoutes.accountUnverified ||
          location == AppRoutes.hostTerms) {
        return AppRoutes.home;
      }
      return null;
  }
}

bool _allowed(Set<String> routes, String location) =>
    routes.contains(location) || _isSupportThread(location);

/// `/contact-us/{reference}` (a support conversation).
bool _isSupportThread(String location) =>
    location.startsWith('${AppRoutes.supportRequests}/') &&
    location.length > AppRoutes.supportRequests.length + 1;
