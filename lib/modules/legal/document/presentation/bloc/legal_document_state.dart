import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/legal_document.dart';

sealed class LegalDocumentState extends Equatable {
  const LegalDocumentState();

  @override
  List<Object?> get props => [];
}

final class LegalDocumentLoading extends LegalDocumentState {
  const LegalDocumentLoading();
}

final class LegalDocumentLoaded extends LegalDocumentState {
  const LegalDocumentLoaded(this.document);

  final LegalDocument document;

  @override
  List<Object?> get props => [document];
}

/// Nothing could be loaded.
final class LegalDocumentLoadFailure extends LegalDocumentState {
  const LegalDocumentLoadFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// A refresh failed; [document] is the copy loaded before.
final class LegalDocumentStale extends LegalDocumentState {
  const LegalDocumentStale(this.document, this.failure);

  final LegalDocument document;
  final Failure failure;

  @override
  List<Object?> get props => [document, failure];
}
