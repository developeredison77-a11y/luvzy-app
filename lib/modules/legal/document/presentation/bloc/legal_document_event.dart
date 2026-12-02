import 'package:equatable/equatable.dart';

import '../../../domain/entities/legal_document.dart';

sealed class LegalDocumentEvent extends Equatable {
  const LegalDocumentEvent();

  @override
  List<Object?> get props => [];
}

/// Load [kind] (also Retry after a failure).
final class LegalDocumentStarted extends LegalDocumentEvent {
  const LegalDocumentStarted(this.kind);

  final LegalDocumentKind kind;

  @override
  List<Object?> get props => [kind];
}

/// Pull to refresh: the page keeps showing what it has meanwhile.
final class LegalDocumentRefreshRequested extends LegalDocumentEvent {
  const LegalDocumentRefreshRequested();
}
