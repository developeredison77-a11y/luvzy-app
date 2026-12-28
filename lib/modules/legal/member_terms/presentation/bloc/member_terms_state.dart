import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../auth/domain/entities/account.dart';

sealed class MemberTermsState extends Equatable {
  const MemberTermsState();

  @override
  List<Object?> get props => [];
}

/// Nothing to ask.
final class MemberTermsIdle extends MemberTermsState {
  const MemberTermsIdle();
}

/// The member is asked to accept [terms]. [request] grows every time the
/// prompt has to be shown again.
sealed class MemberTermsOpen extends MemberTermsState {
  const MemberTermsOpen(this.terms, this.request);

  final MemberTermsStatus terms;
  final int request;

  @override
  List<Object?> get props => [terms, request];
}

final class MemberTermsPrompting extends MemberTermsOpen {
  const MemberTermsPrompting(super.terms, super.request);
}

final class MemberTermsAccepting extends MemberTermsOpen {
  const MemberTermsAccepting(super.terms, super.request);
}

/// Recording failed. [outdated]: the versions changed and were read again.
final class MemberTermsAcceptFailure extends MemberTermsOpen {
  const MemberTermsAcceptFailure(
    super.terms,
    super.request,
    this.failure, {
    this.outdated = false,
  });

  final Failure failure;
  final bool outdated;

  @override
  List<Object?> get props => [...super.props, failure, outdated];
}
