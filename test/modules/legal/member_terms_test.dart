// Existing members accept the current Terms and Community Guidelines: asked
// on app open and again on a refusal, never during a call, never by itself.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/lifecycle/call_activity.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/auth/data/models/account_model.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/legal/domain/usecases/accept_member_terms.dart';
import 'package:luvzy_app/modules/legal/member_terms/presentation/bloc/member_terms_bloc.dart';
import 'package:luvzy_app/modules/legal/member_terms/presentation/bloc/member_terms_event.dart';
import 'package:luvzy_app/modules/legal/member_terms/presentation/bloc/member_terms_state.dart';

import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/legal/fake_legal_repository.dart';

const _required = MemberTermsStatus(
  accepted: false,
  termsVersion: 't1',
  guidelinesVersion: 'g1',
);

const _member = Account(
  id: 1,
  name: 'Ravi',
  role: Account.roleBoy,
  memberTerms: _required,
);

class _Rig {
  final auth = FakeAuthRepository();
  final legal = FakeLegalRepository();
  final calls = StreamController<void>.broadcast();
  bool inCall = false;

  late final bloc = MemberTermsBloc(
    acceptTerms: AcceptMemberTerms(legal),
    refreshSession: RefreshSession(auth),
    watchSessionChanges: WatchSessionChanges(auth),
    callActivity: () => CallActivity(
      inProgress: () => inCall,
      triggers: [calls.stream],
      end: () {},
    ),
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> open([Account account = _member]) {
    bloc.add(MemberTermsAccountChanged(account));
    return settle();
  }

  Future<void> close() async {
    await bloc.close();
    await calls.close();
    await auth.dispose();
  }
}

void main() {
  late _Rig rig;
  setUp(() => rig = _Rig());
  tearDown(() => rig.close());

  test('a required status prompts; nothing is accepted by itself', () async {
    await rig.open();
    expect(rig.bloc.state, isA<MemberTermsPrompting>());
    expect(rig.legal.memberAccepted, isEmpty);
  });

  test('Accept records the shown versions and hides the prompt', () async {
    rig.auth.onRefresh = () async => _member;
    await rig.open();
    rig.bloc.add(const MemberTermsAcceptRequested());
    await rig.settle();
    expect(rig.legal.memberAccepted, [
      ['t1', 'g1'],
    ]);
    expect(rig.bloc.state, isA<MemberTermsIdle>());
  });

  test('Later hides it until the server refuses an action', () async {
    await rig.open();
    rig.bloc.add(const MemberTermsDismissed());
    await rig.open();
    expect(rig.bloc.state, isA<MemberTermsIdle>());

    rig.auth.emit(const SessionTermsRequired());
    await rig.settle();
    expect(rig.bloc.state, isA<MemberTermsPrompting>());
  });

  test('outdated versions are read again', () async {
    rig.legal.onAcceptMember = (_, _) async => throw const Failure(
      FailureKind.validation,
      code: MemberTermsBloc.outdatedCode,
    );
    rig.auth.onRefresh = () async => const Account(
      id: 1,
      name: 'Ravi',
      role: Account.roleBoy,
      memberTerms: MemberTermsStatus(
        accepted: false,
        termsVersion: 't2',
        guidelinesVersion: 'g2',
      ),
    );
    await rig.open();
    rig.bloc.add(const MemberTermsAcceptRequested());
    await rig.settle();
    await rig.settle();
    final state = rig.bloc.state as MemberTermsAcceptFailure;
    expect(state.outdated, isTrue);
    expect(state.terms.termsVersion, 't2');
  });

  test('never prompts during a call; prompts once it ends', () async {
    rig.inCall = true;
    await rig.open();
    expect(rig.bloc.state, isA<MemberTermsIdle>());
    rig.inCall = false;
    rig.calls.add(null);
    await rig.settle();
    await rig.settle();
    expect(rig.bloc.state, isA<MemberTermsPrompting>());
  });

  test('an account without member terms is not asked', () async {
    await rig.open(const Account(id: 1, name: 'Ravi', role: Account.roleBoy));
    expect(rig.bloc.state, isA<MemberTermsIdle>());
    expect(appText.legalMemberTermsAccept, isNotEmpty);
  });

  test('member_terms parses; absence means nothing to accept', () {
    final required = AccountModel.memberTerms({
      'status': 'required',
      'terms_of_service': {'current_version': 't1'},
      'community_guidelines': {'current_version': 'g1'},
    });
    expect(required, _required);
    expect(AccountModel.memberTerms(null), isNull);
    expect(AccountModel.memberTerms({'status': 'accepted'})?.accepted, isTrue);
    expect(
      const Account(
        id: 1,
        name: 'Ravi',
        role: Account.roleBoy,
      ).memberTermsRequired,
      isFalse,
    );
  });
}
