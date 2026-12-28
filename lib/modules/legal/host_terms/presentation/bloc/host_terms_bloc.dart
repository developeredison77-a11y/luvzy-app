import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../auth/domain/usecases/refresh_session.dart';
import '../../../../auth/domain/usecases/sign_out.dart';
import '../../../domain/entities/legal_document.dart';
import '../../../domain/usecases/accept_host_terms.dart';
import '../../../domain/usecases/accept_member_terms.dart';
import '../../../domain/usecases/get_legal_document.dart';
import 'host_terms_event.dart';
import 'host_terms_state.dart';

/// The Host Terms page (the gate target for a host who must accept them):
/// shows the text, records the acceptance, then has the auth gate re-read
/// the account so the router lets her in.
class HostTermsBloc extends Bloc<HostTermsEvent, HostTermsState> {
  HostTermsBloc({
    required GetLegalDocument getLegalDocument,
    required AcceptHostTerms acceptHostTerms,
    required RefreshSession refreshSession,
    required SignOut signOut,
    AcceptMemberTerms? acceptMemberTerms,
  }) : _getLegalDocument = getLegalDocument,
       _acceptHostTerms = acceptHostTerms,
       _acceptMemberTerms = acceptMemberTerms,
       _refreshSession = refreshSession,
       _signOut = signOut,
       super(const HostTermsLoading()) {
    on<HostTermsStarted>(_onStarted);
    on<HostTermsAcceptRequested>(_onAcceptRequested);
    on<HostTermsSignOutRequested>(_onSignOutRequested);
  }

  /// The backend's 409 code for a version that is no longer current.
  static const outdatedCode = 'host_terms_outdated';

  final GetLegalDocument _getLegalDocument;
  final AcceptHostTerms _acceptHostTerms;
  final AcceptMemberTerms? _acceptMemberTerms;
  final RefreshSession _refreshSession;
  final SignOut _signOut;

  Future<void> _onStarted(
    HostTermsStarted event,
    Emitter<HostTermsState> emit,
  ) async {
    emit(const HostTermsLoading());
    try {
      emit(HostTermsReady(await _getLegalDocument(LegalDocumentKind.terms)));
    } on Object catch (error) {
      emit(HostTermsLoadFailure(Failure.from(error)));
    }
  }

  Future<void> _onAcceptRequested(
    HostTermsAcceptRequested event,
    Emitter<HostTermsState> emit,
  ) async {
    final document = state.document;
    if (document == null ||
        state is HostTermsAccepting ||
        state is HostTermsSigningOut) {
      return;
    }
    final version = event.version.isNotEmpty
        ? event.version
        : document.hostTermsVersion ?? '';
    emit(HostTermsAccepting(document));
    try {
      await _acceptHostTerms(version);
    } on Object catch (error) {
      final failure = Failure.from(error);
      final outdated =
          failure.code == outdatedCode ||
          failure.fieldErrors.containsKey('version');
      if (!outdated) {
        emit(HostTermsAcceptFailure(document, failure));
        return;
      }
      // Read the new version into the gate and the new text into the page.
      await _quietly(_refreshSession.call);
      var latest = document;
      try {
        latest = await _getLegalDocument(LegalDocumentKind.terms);
      } on Object {
        // Keep the text already shown.
      }
      emit(HostTermsAcceptFailure(latest, failure, outdated: true));
      return;
    }
    final memberTerms = event.memberTerms;
    final acceptMemberTerms = _acceptMemberTerms;
    if (memberTerms != null && acceptMemberTerms != null) {
      // A failure leaves them required: the app asks again.
      await _quietly(
        () async => acceptMemberTerms(
          termsVersion: memberTerms.termsVersion,
          guidelinesVersion: memberTerms.guidelinesVersion,
        ),
      );
    }
    emit(HostTermsAccepted(document));
    // The gate re-reads the account and the router releases her.
    await _quietly(_refreshSession.call);
  }

  Future<void> _onSignOutRequested(
    HostTermsSignOutRequested event,
    Emitter<HostTermsState> emit,
  ) async {
    if (state is HostTermsSigningOut) return;
    final document = state.document;
    emit(HostTermsSigningOut(document));
    try {
      await _signOut();
    } on Failure catch (failure) {
      if (!isClosed) emit(HostTermsSignOutRefused(document, failure));
    }
  }

  static Future<void> _quietly(Future<Object?> Function() call) async {
    try {
      await call();
    } on Object {
      // Offline: the gate catches up on its next check.
    }
  }
}
