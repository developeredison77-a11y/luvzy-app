import 'package:equatable/equatable.dart';

import '../../../../auth/domain/entities/account.dart';

sealed class MemberTermsEvent extends Equatable {
  const MemberTermsEvent();

  @override
  List<Object?> get props => [];
}

/// The auth gate changed. [account] is set only while the member is past
/// every gate.
final class MemberTermsAccountChanged extends MemberTermsEvent {
  const MemberTermsAccountChanged(this.account, {this.signedOut = false});

  final Account? account;
  final bool signedOut;

  @override
  List<Object?> get props => [account, signedOut];
}

/// The server refused an action until the terms are accepted.
final class MemberTermsSignalled extends MemberTermsEvent {
  const MemberTermsSignalled();
}

/// A call started or ended.
final class MemberTermsCallChanged extends MemberTermsEvent {
  const MemberTermsCallChanged();
}

/// The member pressed Accept.
final class MemberTermsAcceptRequested extends MemberTermsEvent {
  const MemberTermsAcceptRequested();
}

/// "Later", or Back.
final class MemberTermsDismissed extends MemberTermsEvent {
  const MemberTermsDismissed();
}
