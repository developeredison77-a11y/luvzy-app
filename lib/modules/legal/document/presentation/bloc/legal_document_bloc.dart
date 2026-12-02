import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/legal_document.dart';
import '../../../domain/usecases/get_legal_document.dart';
import 'legal_document_event.dart';
import 'legal_document_state.dart';

/// Terms of Service, Privacy Policy or Community Guidelines.
class LegalDocumentBloc extends Bloc<LegalDocumentEvent, LegalDocumentState> {
  LegalDocumentBloc({required GetLegalDocument getLegalDocument})
    : _getLegalDocument = getLegalDocument,
      super(const LegalDocumentLoading()) {
    on<LegalDocumentStarted>(_onStarted);
    on<LegalDocumentRefreshRequested>(_onRefreshRequested);
  }

  final GetLegalDocument _getLegalDocument;
  LegalDocumentKind? _kind;

  Future<void> _onStarted(
    LegalDocumentStarted event,
    Emitter<LegalDocumentState> emit,
  ) async {
    _kind = event.kind;
    emit(const LegalDocumentLoading());
    try {
      emit(LegalDocumentLoaded(await _getLegalDocument(event.kind)));
    } on Object catch (error) {
      emit(LegalDocumentLoadFailure(Failure.from(error)));
    }
  }

  Future<void> _onRefreshRequested(
    LegalDocumentRefreshRequested event,
    Emitter<LegalDocumentState> emit,
  ) async {
    final kind = _kind;
    if (kind == null) return;
    final shown = switch (state) {
      LegalDocumentLoaded(:final document) => document,
      LegalDocumentStale(:final document) => document,
      _ => null,
    };
    if (shown == null) {
      add(LegalDocumentStarted(kind));
      return;
    }
    try {
      emit(LegalDocumentLoaded(await _getLegalDocument(kind)));
    } on Object catch (error) {
      emit(LegalDocumentStale(shown, Failure.from(error)));
    }
  }
}
