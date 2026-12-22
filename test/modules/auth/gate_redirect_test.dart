import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/gate/gate_redirect.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';

import '../../fakes/auth/fake_auth_repository.dart';

/// Representative routes of every area.
const _routes = [
  AppRoutes.boot,
  AppRoutes.welcome,
  AppRoutes.login,
  AppRoutes.otp,
  AppRoutes.phoneLink,
  AppRoutes.phoneLinkOtp,
  AppRoutes.register,
  AppRoutes.setup,
  AppRoutes.verificationPending,
  AppRoutes.accountDeactivated,
  AppRoutes.accountUnverified,
  AppRoutes.terms,
  AppRoutes.privacy,
  AppRoutes.guidelines,
  AppRoutes.hostTerms,
  AppRoutes.home,
  '/profile/12',
  AppRoutes.chats,
  '/chats/5',
  AppRoutes.calls,
  AppRoutes.liveCall,
  AppRoutes.wallet,
  AppRoutes.earnings,
  AppRoutes.withdraw,
  AppRoutes.payoutAccount,
  AppRoutes.notifications,
  AppRoutes.blocked,
  AppRoutes.deleteAccount,
  AppRoutes.help,
  AppRoutes.supportRequests,
  AppRoutes.newSupportRequest,
  '/contact-us/SR-1001',
  AppRoutes.settings,
];

/// Expected target for each route (absent = stays).
void _expectTable(AuthGateState state, Map<String, String> moved) {
  for (final route in _routes) {
    expect(
      gateRedirect(state, route),
      moved[route],
      reason: '${state.runtimeType} at $route',
    );
  }
}

void main() {
  test('checking: everything waits on the boot page', () {
    _expectTable(const AuthGateChecking(), {
      for (final route in _routes)
        if (route != AppRoutes.boot) route: AppRoutes.boot,
    });
  });

  test('signed out: sign-in pages and legal pages only', () {
    const open = {
      AppRoutes.welcome,
      AppRoutes.login,
      AppRoutes.otp,
      AppRoutes.phoneLink,
      AppRoutes.phoneLinkOtp,
      AppRoutes.register,
      AppRoutes.terms,
      AppRoutes.privacy,
      AppRoutes.guidelines,
    };
    for (final state in const [
      AuthGateSignedOut(),
      AuthGateSignedOut(notice: 'Your account is not active.'),
    ]) {
      _expectTable(state, {
        for (final route in _routes)
          if (!open.contains(route)) route: AppRoutes.welcome,
      });
    }
  });

  test('verification pending: the waiting page, support, deletion, legal', () {
    const open = {
      AppRoutes.verificationPending,
      AppRoutes.terms,
      AppRoutes.privacy,
      AppRoutes.guidelines,
      AppRoutes.hostTerms,
      AppRoutes.deleteAccount,
      AppRoutes.help,
      AppRoutes.supportRequests,
      AppRoutes.newSupportRequest,
      '/contact-us/SR-1001',
    };
    _expectTable(const AuthGateVerificationPending(testPendingGirl), {
      for (final route in _routes)
        if (!open.contains(route)) route: AppRoutes.verificationPending,
    });
  });

  test('deactivated: the lock page, support, help and legal only', () {
    const open = {
      AppRoutes.accountDeactivated,
      AppRoutes.terms,
      AppRoutes.privacy,
      AppRoutes.guidelines,
      AppRoutes.help,
      AppRoutes.supportRequests,
      AppRoutes.newSupportRequest,
      '/contact-us/SR-1001',
    };
    // No deletion and no Host Terms for a deactivated account.
    _expectTable(const AuthGateDeactivated(testDeactivatedBoy), {
      for (final route in _routes)
        if (!open.contains(route)) route: AppRoutes.accountDeactivated,
    });
  });

  test('verification removed: the lock page, support, deletion, legal', () {
    const open = {
      AppRoutes.accountUnverified,
      AppRoutes.terms,
      AppRoutes.privacy,
      AppRoutes.guidelines,
      AppRoutes.hostTerms,
      AppRoutes.deleteAccount,
      AppRoutes.help,
      AppRoutes.supportRequests,
      AppRoutes.newSupportRequest,
      '/contact-us/SR-1001',
    };
    _expectTable(const AuthGateVerificationRemoved(testUnverifiedGirl), {
      for (final route in _routes)
        if (!open.contains(route)) route: AppRoutes.accountUnverified,
    });
  });

  test('host terms required: also earnings, withdrawals and payout', () {
    const open = {
      AppRoutes.hostTerms,
      AppRoutes.earnings,
      AppRoutes.withdraw,
      AppRoutes.payoutAccount,
      AppRoutes.notifications,
      AppRoutes.blocked,
      AppRoutes.liveCall,
      AppRoutes.terms,
      AppRoutes.privacy,
      AppRoutes.guidelines,
      AppRoutes.deleteAccount,
      AppRoutes.help,
      AppRoutes.supportRequests,
      AppRoutes.newSupportRequest,
      '/contact-us/SR-1001',
    };
    _expectTable(
      const AuthGateHostTermsRequired(
        testHostTermsGirl,
        currentVersion: '2026-11-24',
      ),
      {
        for (final route in _routes)
          if (!open.contains(route)) route: AppRoutes.hostTerms,
      },
    );
  });

  test('a Host Terms lock arriving during a live call keeps the call page', () {
    expect(
      gateRedirect(
        const AuthGateHostTermsRequired(
          testHostTermsGirl,
          currentVersion: '2026-11-24',
        ),
        AppRoutes.liveCall,
      ),
      isNull,
    );
    // The other lock states still move her off the call page.
    expect(
      gateRedirect(
        const AuthGateVerificationPending(testPendingGirl),
        AppRoutes.liveCall,
      ),
      AppRoutes.verificationPending,
    );
    expect(
      gateRedirect(
        const AuthGateVerificationRemoved(testUnverifiedGirl),
        AppRoutes.liveCall,
      ),
      AppRoutes.accountUnverified,
    );
  });

  test('active: everything but the sign-in and gate pages', () {
    final moved = {
      AppRoutes.boot: AppRoutes.home,
      AppRoutes.welcome: AppRoutes.home,
      AppRoutes.login: AppRoutes.home,
      AppRoutes.otp: AppRoutes.home,
      AppRoutes.phoneLink: AppRoutes.home,
      AppRoutes.phoneLinkOtp: AppRoutes.home,
      AppRoutes.register: AppRoutes.setup,
      AppRoutes.verificationPending: AppRoutes.home,
      AppRoutes.accountDeactivated: AppRoutes.home,
      AppRoutes.accountUnverified: AppRoutes.home,
      AppRoutes.hostTerms: AppRoutes.home,
    };
    _expectTable(const AuthGateActive(account: testBoy), moved);
    // Started offline (account not read yet): same rules.
    _expectTable(const AuthGateActive(), moved);
  });

  test('the bare support list path is not a support thread', () {
    expect(
      gateRedirect(const AuthGateSignedOut(), '/contact-us/'),
      AppRoutes.welcome,
    );
    expect(
      gateRedirect(const AuthGateVerificationPending(testPendingGirl), '/x'),
      AppRoutes.verificationPending,
    );
  });
}
