import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/legal_document.dart';

/// [document] is the Terms of Service once loaded.
sealed class HostTermsState extends Equatable {
  const HostTermsState([this.document]);

  final LegalDocument? document;

  @override
  List<Object?> get props => [document];
}

final class HostTermsLoading extends HostTermsState {
  const HostTermsLoading();
}

final class HostTermsLoadFailure extends HostTermsState {
  const HostTermsLoadFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The text is shown; she can accept.
final class HostTermsReady extends HostTermsState {
  const HostTermsReady(LegalDocument super.document);
}

/// The acceptance is being recorded (further taps are ignored).
final class HostTermsAccepting extends HostTermsState {
  const HostTermsAccepting(LegalDocument super.document);
}

/// Recorded; the auth gate moves her on once it has re-read the account.
final class HostTermsAccepted extends HostTermsState {
  const HostTermsAccepted(LegalDocument super.document);
}

/// Recording failed. [outdated]: the version changed meanwhile, so the
/// text (in [document]) and the gate's version were loaded again.
final class HostTermsAcceptFailure extends HostTermsState {
  const HostTermsAcceptFailure(
    LegalDocument super.document,
    this.failure, {
    this.outdated = false,
  });

  final Failure failure;
  final bool outdated;

  @override
  List<Object?> get props => [document, failure, outdated];
}

final class HostTermsSigningOut extends HostTermsState {
  const HostTermsSigningOut([super.document]);
}

/// Sign out was refused ([failure]: a call is in progress); the page shows it
/// once as a toast and stays as it was.
final class HostTermsSignOutRefused extends HostTermsState {
  const HostTermsSignOutRefused(super.document, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [document, failure];
}
