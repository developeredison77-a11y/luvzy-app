import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/call_lock_codes.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/modules/legal/domain/entities/legal_document.dart';
import 'package:luvzy_app/modules/legal/domain/usecases/accept_host_terms.dart';
import 'package:luvzy_app/modules/legal/domain/usecases/get_legal_document.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/bloc/host_terms_bloc.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/bloc/host_terms_event.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/bloc/host_terms_state.dart';
import 'package:luvzy_app/modules/legal/host_terms/presentation/pages/host_terms_page.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/auth/router_harness.dart';
import '../../fakes/legal/fake_legal_repository.dart';

const _outdated = Failure(
  FailureKind.conflict,
  statusCode: 409,
  code: 'host_terms_outdated',
  serverMessage: 'These Host Terms & Conditions have been updated.',
);

const _newTerms = LegalDocument(
  hostTermsVersion: '2026-12-01',
  sections: [
    LegalSection(
      id: 'host-terms',
      title: 'Host Terms & Conditions (updated)',
      paragraphs: ['New text.'],
    ),
  ],
);

void main() {
  late FakeLegalRepository legal;
  late FakeAuthRepository auth;

  setUp(() {
    legal = FakeLegalRepository();
    auth = FakeAuthRepository()..onRefresh = () async => testActiveGirl;
  });

  tearDown(() => auth.dispose());

  HostTermsBloc build() => HostTermsBloc(
    getLegalDocument: GetLegalDocument(legal),
    acceptHostTerms: AcceptHostTerms(legal),
    refreshSession: RefreshSession(auth),
    signOut: SignOut(auth),
  );

  Future<HostTermsBloc> ready() async {
    final bloc = build();
    addTearDown(bloc.close);
    bloc.add(const HostTermsStarted());
    await bloc.stream.firstWhere((s) => s is HostTermsReady);
    return bloc;
  }

  group('HostTermsBloc', () {
    test('loads the Terms of Service', () async {
      final bloc = build();
      addTearDown(bloc.close);
      bloc.add(const HostTermsStarted());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const HostTermsLoading(),
          const HostTermsReady(testTerms),
        ]),
      );
      expect(legal.requested, [LegalDocumentKind.terms]);
      expect(testTerms.hostTermsSections.single.id, 'host-terms');
    });

    test('a load error, then Retry', () async {
      var fail = true;
      legal.onDocument = (_) async {
        if (fail) throw const Failure(FailureKind.network);
        return testTerms;
      };
      final bloc = build();
      addTearDown(bloc.close);
      bloc.add(const HostTermsStarted());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const HostTermsLoading(),
          const HostTermsLoadFailure(Failure(FailureKind.network)),
        ]),
      );
      fail = false;
      bloc.add(const HostTermsStarted());
      await bloc.stream.firstWhere((s) => s is HostTermsReady);
    });

    test(
      'accepting records the gate version, then re-reads the account',
      () async {
        final bloc = await ready();
        bloc.add(const HostTermsAcceptRequested('2026-11-24'));
        await expectLater(
          bloc.stream,
          emitsInOrder([
            const HostTermsAccepting(testTerms),
            const HostTermsAccepted(testTerms),
          ]),
        );
        await settle();
        expect(legal.accepted, ['2026-11-24']);
        expect(auth.refreshCalls, 1);
      },
    );

    test('without a gate version the document version is used', () async {
      final bloc = await ready();
      bloc.add(const HostTermsAcceptRequested(''));
      await bloc.stream.firstWhere((s) => s is HostTermsAccepted);
      expect(legal.accepted, ['2026-11-24']);
    });

    test('a double tap records once', () async {
      final answer = Completer<void>();
      legal.onAccept = (_) => answer.future;
      final bloc = await ready();
      bloc
        ..add(const HostTermsAcceptRequested('2026-11-24'))
        ..add(const HostTermsAcceptRequested('2026-11-24'));
      await settle();
      expect(legal.accepted, hasLength(1));
      answer.complete();
      await bloc.stream.firstWhere((s) => s is HostTermsAccepted);
      expect(legal.accepted, hasLength(1));
    });

    test('409 outdated: the gate and the text are loaded again', () async {
      final bloc = await ready();
      legal.onAccept = (_) async => throw _outdated;
      legal.onDocument = (_) async => _newTerms;
      bloc.add(const HostTermsAcceptRequested('2026-11-24'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const HostTermsAccepting(testTerms),
          const HostTermsAcceptFailure(_newTerms, _outdated, outdated: true),
        ]),
      );
      expect(auth.refreshCalls, 1);
      expect(legal.requested, hasLength(2));
    });

    test('422 on the version counts as outdated too', () async {
      const invalid = Failure(
        FailureKind.validation,
        fieldErrors: {
          'version': ['The version field is required.'],
        },
      );
      final bloc = await ready();
      legal.onAccept = (_) async => throw invalid;
      bloc.add(const HostTermsAcceptRequested(''));
      final failure = await bloc.stream.firstWhere(
        (s) => s is HostTermsAcceptFailure,
      );
      expect((failure as HostTermsAcceptFailure).outdated, isTrue);
    });

    test('other failures keep the text and allow another try', () async {
      const unavailable = Failure(
        FailureKind.conflict,
        statusCode: 409,
        code: 'host_terms_unavailable',
        serverMessage: 'The Host Terms are being updated.',
      );
      final bloc = await ready();
      legal.onAccept = (_) async => throw unavailable;
      bloc.add(const HostTermsAcceptRequested('2026-11-24'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const HostTermsAccepting(testTerms),
          const HostTermsAcceptFailure(testTerms, unavailable),
        ]),
      );
      expect(auth.refreshCalls, 0);
      legal.onAccept = (_) async {};
      bloc.add(const HostTermsAcceptRequested('2026-11-24'));
      await bloc.stream.firstWhere((s) => s is HostTermsAccepted);
    });

    test('sign out is refused during a call, every time', () async {
      var inCall = true;
      final bloc = HostTermsBloc(
        getLegalDocument: GetLegalDocument(legal),
        acceptHostTerms: AcceptHostTerms(legal),
        refreshSession: RefreshSession(auth),
        signOut: SignOut(auth, callInProgress: () => inCall),
      );
      addTearDown(bloc.close);
      bloc.add(const HostTermsStarted());
      await bloc.stream.firstWhere((s) => s is HostTermsReady);
      const refusal = Failure(
        FailureKind.conflict,
        code: CallLockCodes.signOutInCall,
      );
      final seen = <HostTermsState>[];
      final sub = bloc.stream.listen(seen.add);
      for (var i = 0; i < 2; i++) {
        bloc.add(const HostTermsSignOutRequested());
        await settle();
      }
      unawaited(sub.cancel());
      expect(auth.signOutCalls, 0);
      expect(seen.whereType<HostTermsSignOutRefused>().length, 2);
      expect(bloc.state, const HostTermsSignOutRefused(testTerms, refusal));
      inCall = false;
      bloc.add(const HostTermsSignOutRequested());
      await settle();
      expect(auth.signOutCalls, 1);
    });

    test('sign out', () async {
      final bloc = await ready();
      bloc.add(const HostTermsSignOutRequested());
      await settle();
      expect(bloc.state, const HostTermsSigningOut(testTerms));
      expect(auth.signOutCalls, 1);
    });
  });

  group('HostTermsPage', () {
    Future<AuthGateBloc> gateAt(SessionRestore restore) async {
      auth.onRestore = () async => restore;
      final gate = gateFor(auth, HookLog());
      final resolved = gate.stream.first;
      gate.add(const AuthGateStarted());
      await resolved;
      return gate;
    }

    Future<AuthGateBloc> pumpPage(
      WidgetTester tester,
      SessionRestore restore,
    ) async {
      final gate = (await tester.runAsync(() => gateAt(restore)))!;
      addTearDown(gate.close);
      await pumpRouter(
        tester,
        initial: AppRoutes.hostTerms,
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        routes: [
          GoRoute(
            path: AppRoutes.hostTerms,
            builder: (context, state) => BlocProvider(
              create: (_) => build()..add(const HostTermsStarted()),
              child: const HostTermsPage(),
            ),
          ),
          stubRoute(AppRoutes.terms),
          stubRoute(AppRoutes.earnings),
        ],
      );
      return gate;
    }

    testWidgets('accepting needs the checkbox; then the gate lets her in', (
      tester,
    ) async {
      final gate = await pumpPage(
        tester,
        const SessionRestored(testHostTermsGirl),
      );
      expect(find.text('Our Host Terms have been updated'), findsOneWidget);
      expect(find.text('Version 2026-11-24'), findsOneWidget);
      // Only the Host Terms section of the Terms of Service.
      expect(find.text('Host Terms & Conditions'), findsOneWidget);
      expect(find.text('Agreement and service operator'), findsNothing);
      expect(find.text('View or withdraw your earnings'), findsOneWidget);

      await tester.ensureVisible(find.text('Accept and continue'));
      await tester.tap(find.text('Accept and continue'));
      await tester.pump();
      expect(legal.accepted, isEmpty);

      await tester.tap(
        find.text('I have read and accept the Host Terms & Conditions.'),
      );
      await tester.pump();
      await tester.tap(find.text('Accept and continue'));
      await tester.runAsync(settle);
      await tester.pump();
      expect(legal.accepted, ['2026-11-24']);
      expect(gate.state, const AuthGateActive(account: testActiveGirl));
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a version change unticks the box and shows the new text', (
      tester,
    ) async {
      const updated = Account(
        id: 3,
        name: 'Meera Nair',
        role: Account.roleGirl,
        hostTerms: HostTermsStatus(
          accepted: false,
          currentVersion: '2026-12-01',
        ),
      );
      auth.onRefresh = () async => updated;
      legal.onAccept = (_) async => throw _outdated;
      final gate = await pumpPage(
        tester,
        const SessionRestored(testHostTermsGirl),
      );
      legal.onDocument = (_) async => _newTerms;
      await tester.tap(
        find.text('I have read and accept the Host Terms & Conditions.'),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Accept and continue'));
      await tester.tap(find.text('Accept and continue'));
      await tester.runAsync(settle);
      await tester.pump();
      expect(find.text('Host Terms & Conditions (updated)'), findsOneWidget);
      expect(find.text('Version 2026-12-01'), findsOneWidget);
      expect(
        gate.state,
        const AuthGateHostTermsRequired(updated, currentVersion: '2026-12-01'),
      );
      final box = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );
      expect(box.value, isFalse);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a pending girl sees no earnings link', (tester) async {
      await pumpPage(tester, const SessionRestored(testPendingGirl));
      expect(find.text('Accept the Host Terms'), findsOneWidget);
      expect(find.text('View or withdraw your earnings'), findsNothing);
    });
  });
}
