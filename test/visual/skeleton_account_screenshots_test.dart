// Screenshot harness for the account-area loading skeletons (wallet, earnings,
// payout account, withdraw, host plans, spotlight, settings, my profile, edit
// profile, legal document, host terms, help, support requests, support
// thread). Same idea as skeleton_screenshots_test.dart: for every screen it
// writes the page in its loading state and in its loaded state:
//   <screen>-loading.png and <screen>-loaded.png
// (360x800 dp at device pixel ratio 2 unless the entry asks for a taller
// view). The loading bones must sit exactly where the loaded content is.
//
// Skipped unless `--dart-define=LUVZY_SHOTS_DIR=<dir>` is given. It makes no
// assertions about looks; exceptions raised while rendering go to
// `exceptions.txt` next to the images.
//
// To add a screen, append a `_Screen` to [_screens]: give it a name, the role
// the signed-in member has, a `serve` that registers the fake API (always
// through `env.routes`, so the loading shot holds every request) and a `page`
// that builds the screen with its Bloc.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/restore_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_event.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/pages/earnings_page.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/bloc/payout_account_event.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/pages/payout_account_page.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_event.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/pages/withdraw_page.dart';
import 'package:luvzy_app/modules/host_plans/domain/entities/host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/repositories/host_plans_repository.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_current_host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_host_plans.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/select_host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/watch_host_plan_changes.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_bloc.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_event.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/pages/host_plans_page.dart';
import 'package:luvzy_app/modules/legal/document/presentation/bloc/legal_document_bloc.dart';
import 'package:luvzy_app/modules/legal/document/presentation/bloc/legal_document_event.dart';
import 'package:luvzy_app/modules/legal/document/presentation/pages/legal_document_page.dart';
import 'package:luvzy_app/modules/legal/domain/entities/legal_document.dart';
import 'package:luvzy_app/modules/legal/domain/usecases/accept_host_terms.dart';
import 'package:luvzy_app/modules/legal/domain/usecases/get_legal_document.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/bloc/host_terms_bloc.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/bloc/host_terms_event.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/pages/host_terms_page.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_event.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/pages/edit_profile_page.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_event.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/pages/my_profile_page.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/bloc/settings_event.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/pages/settings_page.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_availability.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_booking.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_settings.dart';
import 'package:luvzy_app/modules/spotlight/domain/repositories/spotlight_repository.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/book_spotlight.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_availability.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_bookings.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_settings.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/quote_spotlight.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/watch_spotlight_changes.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/bloc/spotlight_bloc.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/bloc/spotlight_event.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/pages/spotlight_page.dart';
import 'package:luvzy_app/modules/support/help/presentation/bloc/help_event.dart';
import 'package:luvzy_app/modules/support/help/presentation/pages/help_page.dart';
import 'package:luvzy_app/modules/support/requests/presentation/bloc/support_requests_event.dart';
import 'package:luvzy_app/modules/support/requests/presentation/pages/support_requests_page.dart';
import 'package:luvzy_app/modules/support/thread/presentation/bloc/support_thread_event.dart';
import 'package:luvzy_app/modules/support/thread/presentation/pages/support_thread_page.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/play_order.dart';
import 'package:luvzy_app/modules/wallet/domain/services/alternative_billing.dart';
import 'package:luvzy_app/modules/wallet/domain/services/razorpay_gateway.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/create_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_packages.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_orders.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_transactions.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/report_coin_order_failure.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/verify_coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';
import 'package:luvzy_app/modules/wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_event.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/pages/wallet_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../fakes/auth/fake_auth_repository.dart';
import '../fakes/core/fake_http_adapter.dart';
import '../fakes/earnings/earnings_kit.dart';
import '../fakes/profile/profile_kit.dart';
import '../fakes/settings/settings_kit.dart';
import '../fakes/support/module_test_kit.dart';
import '../fakes/support/support_kit.dart';
import '../fakes/legal/fake_legal_repository.dart';
import '../helpers/app_fonts.dart';
import '../helpers/fake_photos.dart';

const _shotsDir = String.fromEnvironment('LUVZY_SHOTS_DIR');
const _width = 360.0;
const _defaultHeight = 800.0;
const _dpr = 2.0;

/// Registers routes on the kit's adapter; in the loading shot every route
/// holds its request until the test ends.
class _Routes extends FakeHttpAdapter {
  _Routes(this._target, this._env);

  final FakeHttpAdapter _target;
  final _Env _env;

  @override
  void on(String method, String path, FakeHandler handler) =>
      _target.on(method, path, (request) {
        if (_env.loading) {
          final held = Completer<FakeResponse>();
          _env.gates.add(held);
          return held.future;
        }
        return handler(request);
      });
}

/// What a screen needs to be shot: the fake API of one state and the page.
class _Env {
  _Env(this.kit, {required this.loading}) {
    routes = _Routes(kit.adapter, this);
  }

  final ModuleTestKit kit;

  /// True for the loading shot: every request is held.
  final bool loading;
  final gates = <Completer<FakeResponse>>[];
  late final FakeHttpAdapter routes;

  /// A repository answer: held for ever in the loading shot (no timer is
  /// involved), else [value].
  Future<T> hold<T>(FutureOr<T> Function() value) {
    if (loading) return Completer<T>().future;
    return Future.sync(value);
  }
}

class _Screen {
  const _Screen({
    required this.name,
    required this.serve,
    required this.page,
    this.role = Account.roleBoy,
    this.height = _defaultHeight,
    this.scaffold = false,
  });

  /// File name stem, `<name>-loading.png` and `<name>-loaded.png`.
  final String name;

  /// The signed-in member's role (decides `isGirlMember`).
  final String role;
  final void Function(_Env env) serve;
  final Widget Function(_Env env) page;
  final double height;

  /// The page has no Scaffold of its own (the shell gives it one).
  final bool scaffold;
}

/// An [AuthGateBloc] that is already in [state] (it never starts).
class _GateStub extends AuthGateBloc {
  _GateStub(AuthGateState state, FakeAuthRepository repository)
    : super(
        restoreSession: RestoreSession(repository),
        refreshSession: RefreshSession(repository),
        watchSessionChanges: WatchSessionChanges(repository),
        watchAccountChanges: WatchAccountChanges(repository),
        hooks: SessionHooks(),
      ) {
    emit(state);
  }
}

class _CallActivity implements WatchCallActivity {
  final controller = StreamController<CallActivity>.broadcast();

  @override
  Stream<CallActivity> call() => controller.stream;
}

class _Gateway implements RazorpayGateway {
  @override
  Stream<RazorpayEvent> get events => const Stream.empty();

  @override
  void open(Map<String, Object?> options) {}

  @override
  void dispose() {}
}

class _Billing implements AlternativeBillingChoice {
  @override
  Future<AlternativeBillingResult> chooseBilling(
    pack, {
    PlayOrder? playOrder,
  }) async => const AlternativeBillingUnavailable();
}

// ---------------------------------------------------------------------------
// Wallet
// ---------------------------------------------------------------------------

Map<String, Object?> _page(List<Map<String, Object?>> rows) => {
  'data': rows,
  'meta': {
    'current_page': 1,
    'last_page': 1,
    'per_page': 20,
    'total': rows.length,
  },
};

void _serveWallet(_Env env) {
  Map<String, Object?> pack(
    int id,
    int coins,
    int bonus,
    int price, [
    String? label,
  ]) => {
    'id': id,
    'code': 'PACK$id',
    'name': 'Pack $id',
    'coins': coins,
    'bonus_coins': bonus,
    'total_coins': coins + bonus,
    'price_minor': price,
    'currency': 'INR',
    'label': label,
  };
  env.routes
    ..reply('GET', '/wallet', 200, {
      'data': {
        'balance': 12500,
        'payments': {'enabled': true, 'provider': 'razorpay', 'mode': 'test'},
      },
    })
    ..reply('GET', '/wallet/packages', 200, {
      'data': [
        pack(1, 100, 0, 9900),
        pack(2, 500, 50, 49900, 'Trending'),
        pack(3, 1000, 200, 99900, 'Popular'),
        pack(4, 2000, 500, 199900),
        pack(5, 5000, 1500, 499900),
        pack(6, 10000, 4000, 999900),
      ],
    })
    ..reply(
      'GET',
      '/wallet/transactions',
      200,
      _page([
        for (var i = 0; i < 6; i++)
          {
            'id': '${50 + i}',
            'direction': i.isEven ? 'debit' : 'credit',
            'coins': i.isEven ? 120 : 500,
            'balance_after': 12500 - i * 120,
            'type': 'call',
            'description': i.isEven
                ? 'Video call with Aadhya'
                : 'Coin pack bought',
            'created_at': '2026-12-${10 - i}T18:30:00+00:00',
          },
      ]),
    )
    ..reply('GET', '/wallet/orders', 200, _page([]));
}

Widget _walletPage(_Env env) {
  final repository = WalletRepositoryImpl(
    WalletRemoteDataSource(env.kit.api),
    env.kit.hub,
  );
  return MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => WalletBloc(
          getSummary: GetWalletSummary(repository),
          getPackages: GetCoinPackages(repository),
          getTransactions: GetWalletTransactions(repository),
          getOrders: GetWalletOrders(repository),
          watchChanges: WatchWalletChanges(repository),
          watchCallActivity: _CallActivity(),
        )..add(const WalletStarted()),
      ),
      BlocProvider(
        create: (_) => PurchaseBloc(
          checkoutEnabled: true,
          gateway: _Gateway(),
          billing: _Billing(),
          createOrder: CreateCoinOrder(repository),
          verifyOrder: VerifyCoinOrder(repository),
          reportFailure: ReportCoinOrderFailure(repository),
          getOrder: GetCoinOrder(repository),
          platformName: () => 'ios',
        ),
      ),
    ],
    child: const WalletPage(checkoutEnabled: true),
  );
}

// ---------------------------------------------------------------------------
// Earnings
// ---------------------------------------------------------------------------

void _serveEarnings(_Env env) {
  stubHostEarnings(env.routes);
  env.routes
    ..reply('GET', '/host/earnings/chart', 200, {
      'data': {
        'period': '7d',
        'total_earnings': '1860.00',
        'points': [
          for (var i = 0; i < 7; i++)
            {
              'date': '2026-12-${10 + i}',
              'label': '${10 + i} Dec',
              'earnings_amount': '${[120, 240, 180, 360, 300, 420, 240][i]}.00',
            },
        ],
      },
    })
    ..on('GET', '/host/earnings/transactions', (request) {
      return FakeResponse.json(200, {
        'data': {
          'data': [
            for (var i = 0; i < 6; i++)
              {
                'transaction_id': 'tx$i',
                'type': i.isEven ? 'video' : 'audio',
                'host_earnings': 24000 + i * 1200,
                'finalized_amount': 24000 + i * 1200,
                'date': '2026-12-${16 - i}T10:00:00+05:30',
                'interaction_reference': 'call:$i',
              },
          ],
          'current_page': 1,
          'last_page': 1,
        },
      });
    });
}

// ---------------------------------------------------------------------------
// Host plans and Spotlight (scripted repositories)
// ---------------------------------------------------------------------------

class _Plans implements HostPlansRepository {
  _Plans(this.env);

  final _Env env;

  static const _earnings = HostPlanEarnings(
    chatPackage: 3600,
    audioMinute: 720,
    videoMinute: 1440,
  );

  HostPlan _plan(int id, String name, int coins, String share) => HostPlan(
    id: id,
    name: name,
    slug: name.toLowerCase(),
    description: id == 1 ? 'Our starter plan for new hosts.' : null,
    isDefault: id == 1,
    chatMessageLimit: 20,
    chatCoinsPerPackage: coins * 5,
    audioCoinsPerMinute: coins,
    videoCoinsPerMinute: coins * 2,
    commissionPercentage: share,
    earnings: _earnings,
  );

  @override
  Future<List<HostPlan>> plans() => env.hold(
    () => [
      _plan(1, 'Basic', 10, '50.00'),
      _plan(2, 'Silver', 12, '60.00'),
      _plan(3, 'Gold', 16, '70.00'),
    ],
  );

  @override
  Future<CurrentHostPlan> current() => env.hold(
    () => CurrentHostPlan(
      plan: _plan(2, 'Silver', 12, '60.00'),
      selectedAt: DateTime(2026, 11, 20),
      changeIntervalDays: 30,
    ),
  );

  @override
  Future<CurrentHostPlan> select(int planId) => throw UnimplementedError();

  @override
  Stream<void> watchChanges() => const Stream.empty();
}

class _Spotlight implements SpotlightRepository {
  _Spotlight(this.env, {required this.canBook});

  final _Env env;
  final bool canBook;

  @override
  Stream<void> watchChanges() => const Stream.empty();

  @override
  Future<SpotlightSettings> settings() => env.hold(
    () => SpotlightSettings(
      enabled: true,
      visible: true,
      pricing: const SpotlightPricing(
        oneDay: 500,
        threeDay: 1200,
        sevenDay: 2500,
        customPerDay: 400,
      ),
      minimumDays: 1,
      maximumDays: 7,
      advanceDays: 30,
      timezone: 'Asia/Kolkata',
      cancellationPolicy: '',
      canBook: canBook,
    ),
  );

  @override
  Future<List<SpotlightDay>> availability({
    required String from,
    required String to,
  }) => env.hold(() {
    final today = DateTime.now();
    String iso(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    return [
      SpotlightDay(
        date: iso(DateTime(today.year, today.month, today.day - 1)),
        status: SpotlightDayStatus.past,
      ),
      for (var i = 0; i < 30; i++)
        SpotlightDay(
          date: iso(DateTime(today.year, today.month, today.day + i)),
          status: i % 6 == 3
              ? SpotlightDayStatus.reserved
              : SpotlightDayStatus.available,
        ),
    ];
  });

  @override
  Future<List<SpotlightBooking>> bookings() => env.hold(() => const []);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected Spotlight request');
}

Widget _spotlightPage(_Env env, {required bool canBook}) {
  final repository = _Spotlight(env, canBook: canBook);
  final wallet = WalletRepositoryImpl(
    WalletRemoteDataSource(env.kit.api),
    env.kit.hub,
  );
  env.routes.reply('GET', '/wallet', 200, {
    'data': {
      'balance': 12500,
      'payments': {'enabled': false},
    },
  });
  return BlocProvider(
    create: (_) => SpotlightBloc(
      getSettings: GetSpotlightSettings(repository),
      getAvailability: GetSpotlightAvailability(repository),
      quote: QuoteSpotlight(repository),
      book: BookSpotlight(repository),
      getBookings: GetSpotlightBookings(repository),
      getWalletSummary: GetWalletSummary(wallet),
      watchChanges: WatchSpotlightChanges(repository),
      checkoutEnabled: false,
    )..add(const SpotlightStarted()),
    child: const SpotlightPage(),
  );
}

// ---------------------------------------------------------------------------
// Legal
// ---------------------------------------------------------------------------

LegalDocument _longTerms() => LegalDocument(
  lastUpdated: '24 November 2026',
  hostTermsVersion: '2026-11-24',
  sections: [
    for (var i = 0; i < 5; i++)
      LegalSection(
        id: i == 3 ? 'host-terms' : 'section-$i',
        title: 'Using your account safely',
        paragraphs: const [
          'These terms explain how the service works, what you can expect '
              'from us and what we expect from you when you use the app, so '
              'please read them with care before you continue.',
        ],
        bullets: i.isOdd
            ? const [
                'Keep your login details private and never share a code.',
                'Tell us at once if you think someone else used your account.',
              ]
            : const [],
      ),
  ],
);

class _Legal extends FakeLegalRepository {
  _Legal(this.env) {
    onDocument = (_) => env.hold(_longTerms);
  }

  final _Env env;
}

LegalDocumentBloc _legalBloc(_Env env) =>
    LegalDocumentBloc(getLegalDocument: GetLegalDocument(_Legal(env)))
      ..add(const LegalDocumentStarted(LegalDocumentKind.terms));

// ---------------------------------------------------------------------------
// Profile, settings, support
// ---------------------------------------------------------------------------

void _serveProfile(_Env env, {required String role}) {
  env.routes
    ..reply(
      'GET',
      '/auth/me',
      200,
      accountJson(dob: '2000-06-15', city: 'Bengaluru', role: role),
    )
    ..reply('GET', '/home', 200, {
      'profile': {
        'id': 1,
        'name': 'Asha Rao',
        'bio':
            'Coffee, long walks and old Hindi songs. I love travelling to '
            'small towns, trying street food and good conversations.',
        'work': 'Product designer',
        'interests': ['Travel', 'Music', 'Photography', 'Cooking'],
        'online': true,
      },
    })
    ..reply('GET', '/home/profile/photo/status', 200, {
      'status': 'approved',
      'reason': null,
      'submitted_at': null,
      'reviewed_at': null,
      'photo': null,
    })
    ..reply('GET', '/host/ratings', 200, {
      'summary': {
        'average': 4.5,
        'total': 12,
        'distribution': {'1': 0, '2': 0, '3': 1, '4': 4, '5': 7},
      },
      'data': <Object?>[],
      'meta': {'current_page': 1, 'last_page': 1, 'per_page': 20, 'total': 12},
    });
}

void _serveSettings(_Env env, {required String role}) {
  env.routes
    ..reply('GET', '/auth/me', 200, settingsAccountJson(role: role))
    ..reply('GET', '/home', 200, homeJson())
    ..reply('GET', '/notification-preferences', 200, {
      'notifications_enabled': true,
      'promotional_notifications_enabled': true,
    });
}

String _reference(int i) => 'SR-${1042 - i}';

void _serveSupportRequests(_Env env) {
  env.routes.reply('GET', '/support/requests', 200, {
    'data': [
      for (var i = 0; i < 4; i++)
        requestJson(
            _reference(i),
            'My withdrawal has not arrived',
            status: i < 2 ? 'open' : 'resolved',
            replied: i.isEven,
            unread: i == 0 ? 1 : 0,
            topic: 'earnings',
          )
          ..['last_message'] =
              'Thanks for writing to us. We checked your payout and it will '
              'reach your bank account within two working days.',
    ],
  });
}

final _screens = <_Screen>[
  _Screen(name: 'wallet', serve: _serveWallet, page: _walletPage, height: 1200),
  _Screen(
    name: 'earnings',
    role: Account.roleGirl,
    height: 1400,
    serve: _serveEarnings,
    page: (env) => BlocProvider(
      create: (_) =>
          EarningsRig(env.kit).earningsBloc()..add(const EarningsStarted()),
      child: const EarningsPage(),
    ),
  ),
  _Screen(
    name: 'payout-account',
    role: Account.roleGirl,
    serve: (env) => stubHostEarnings(env.routes),
    page: (env) => BlocProvider(
      create: (_) =>
          EarningsRig(env.kit).payoutAccountBloc()
            ..add(const PayoutAccountStarted()),
      child: const PayoutAccountPage(),
    ),
  ),
  _Screen(
    name: 'withdraw',
    role: Account.roleGirl,
    serve: (env) => stubHostEarnings(env.routes),
    page: (env) => BlocProvider(
      create: (_) =>
          EarningsRig(env.kit).withdrawBloc()..add(const WithdrawStarted()),
      child: const WithdrawPage(),
    ),
  ),
  _Screen(
    name: 'host-plans',
    role: Account.roleGirl,
    height: 1100,
    serve: (env) {},
    page: (env) {
      final repository = _Plans(env);
      return BlocProvider(
        create: (_) => HostPlansBloc(
          getPlans: GetHostPlans(repository),
          getCurrent: GetCurrentHostPlan(repository),
          selectPlan: SelectHostPlan(repository),
          watchChanges: WatchHostPlanChanges(repository),
        )..add(const HostPlansStarted()),
        child: const HostPlansPage(),
      );
    },
  ),
  _Screen(
    name: 'spotlight-boy',
    height: 1300,
    serve: (env) {},
    page: (env) => _spotlightPage(env, canBook: true),
  ),
  _Screen(
    name: 'spotlight-girl',
    role: Account.roleGirl,
    serve: (env) {},
    page: (env) => _spotlightPage(env, canBook: false),
  ),
  for (final role in [Account.roleBoy, Account.roleGirl]) ...[
    _Screen(
      name: 'settings-$role',
      role: role,
      height: 1000,
      serve: (env) => _serveSettings(env, role: role),
      page: (env) => BlocProvider(
        create: (_) =>
            SettingsKit(env.kit).bloc()..add(const SettingsStarted()),
        child: const SettingsPage(),
      ),
    ),
    _Screen(
      name: 'my-profile-$role',
      role: role,
      scaffold: true,
      height: 1100,
      serve: (env) => _serveProfile(env, role: role),
      page: (env) => BlocProvider(
        create: (_) =>
            ProfileKit(env.kit).myProfileBloc()..add(const MyProfileStarted()),
        child: const MyProfilePage(),
      ),
    ),
  ],
  _Screen(
    name: 'edit-profile',
    scaffold: true,
    height: 1100,
    serve: (env) => _serveProfile(env, role: Account.roleBoy),
    page: (env) => BlocProvider(
      create: (_) =>
          ProfileKit(env.kit).editProfileBloc()
            ..add(const EditProfileStarted()),
      child: const EditProfilePage(),
    ),
  ),
  _Screen(
    name: 'legal-document',
    serve: (env) {},
    page: (env) => BlocProvider(
      create: (_) => _legalBloc(env),
      child: const LegalDocumentPage(kind: LegalDocumentKind.terms),
    ),
  ),
  _Screen(
    name: 'host-terms',
    role: Account.roleGirl,
    height: 1200,
    serve: (env) {},
    page: (env) {
      final legal = _Legal(env);
      final auth = FakeAuthRepository();
      return BlocProvider(
        create: (_) => HostTermsBloc(
          getLegalDocument: GetLegalDocument(legal),
          acceptHostTerms: AcceptHostTerms(legal),
          refreshSession: RefreshSession(auth),
          signOut: SignOut(auth),
        )..add(const HostTermsStarted()),
        child: const HostTermsPage(),
      );
    },
  ),
  _Screen(
    name: 'help',
    height: 1000,
    serve: (env) => env.routes.reply('GET', '/documents/faq', 200, faqJson()),
    page: (env) => BlocProvider(
      create: (_) => SupportKit(env.kit).helpBloc()..add(const HelpStarted()),
      child: const HelpPage(),
    ),
  ),
  _Screen(
    name: 'support-requests',
    height: 1000,
    serve: _serveSupportRequests,
    page: (env) => BlocProvider(
      create: (_) =>
          SupportKit(env.kit).requestsBloc()
            ..add(const SupportRequestsStarted()),
      child: const SupportRequestsPage(),
    ),
  ),
  _Screen(
    name: 'support-thread',
    serve: (env) {
      env.routes
        ..reply(
          'GET',
          '/support/requests/$testReference',
          200,
          threadJson(
            subject: 'My withdrawal has not arrived',
            messages: [
              messageJson(
                1,
                'Hello, thanks for contacting us. Could you tell us the date '
                'of your withdrawal request?',
                mine: false,
              ),
              messageJson(2, 'I asked for it on 10 December.'),
              messageJson(
                3,
                'Thank you. We checked your payout and it will reach your '
                'bank account within two working days.',
                mine: false,
              ),
            ],
          ),
        )
        ..reply('POST', '/support/requests/$testReference/read', 200, {});
    },
    page: (env) => BlocProvider(
      create: (_) =>
          SupportKit(env.kit).threadBloc()
            ..add(const SupportThreadStarted(testReference)),
      child: const SupportThreadPage(),
    ),
  ),
];

/// Writes each captured image into [dir] under the name the test asks for.
class _ShotWriter extends GoldenFileComparator {
  _ShotWriter(this.dir);

  final String dir;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    await update(golden, imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final file = File('$dir/${golden.pathSegments.last}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(imageBytes);
  }
}

final _exceptions = <String>[];

Future<void> _shoot(
  WidgetTester tester,
  _Screen screen, {
  required bool loading,
}) async {
  tester.view.physicalSize = Size(_width * _dpr, screen.height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  final kit = ModuleTestKit();
  final env = _Env(kit, loading: loading);
  screen.serve(env);
  final repository = FakeAuthRepository();
  final gate = _GateStub(
    AuthGateActive(
      account: Account(
        id: 1,
        name: 'Asha Rao',
        role: screen.role,
        dateOfBirth: DateTime(2000, 6, 15),
        city: 'Bengaluru',
      ),
    ),
    repository,
  );
  addTearDown(() async {
    for (final held in env.gates) {
      if (!held.isCompleted) {
        held.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await gate.close();
    await repository.dispose();
    await kit.dispose();
  });

  await pumpRouted(
    tester,
    mediaAuth: MediaAuth(kit.api),
    initial: '/shot',
    routes: [
      GoRoute(
        path: '/shot',
        builder: (context, state) => BlocProvider<AuthGateBloc>.value(
          value: gate,
          child: screen.scaffold
              ? Scaffold(body: screen.page(env))
              : screen.page(env),
        ),
      ),
    ],
  );
  await tester.pumpAndSettle();
  if (!loading) await FakePhotos.settle(tester);
  final name = '${screen.name}-${loading ? 'loading' : 'loaded'}';
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$name.png'));
  final error = tester.takeException();
  if (error != null) _exceptions.add('$name: $error');

  // Release the held requests so no request timeout outlives the test.
  for (final held in env.gates) {
    if (!held.isCompleted) {
      held.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    }
  }
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  tester.takeException();
}

void main() {
  if (_shotsDir.isEmpty) {
    test(
      'account skeleton screenshots',
      () {},
      skip: 'set --dart-define=LUVZY_SHOTS_DIR=<dir> to capture',
    );
    return;
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FakePhotos.install();
    await loadAppFonts();
    WidgetsApp.debugAllowBannerOverride = false;
    goldenFileComparator = _ShotWriter(_shotsDir);
  });

  tearDownAll(() async {
    final file = File('$_shotsDir/exceptions.txt');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      _exceptions.isEmpty ? 'none\n' : '${_exceptions.join('\n---\n')}\n',
    );
  });

  for (final screen in _screens) {
    for (final loading in const [true, false]) {
      testWidgets('${screen.name} ${loading ? 'loading' : 'loaded'}', (
        tester,
      ) async {
        // Real (blurred) shadows so glows look as on a device.
        debugDisableShadows = false;
        try {
          await _shoot(tester, screen, loading: loading);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
