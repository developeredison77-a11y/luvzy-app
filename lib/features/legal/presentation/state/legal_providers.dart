import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../data/legal_models.dart';
import '../../data/legal_repository.dart';

/// One legal document. Kept for the whole app session, so reopening it shows
/// the copy at once; a refresh that fails keeps that copy on screen (Riverpod
/// keeps the previous value on the error state), as the website does with its
/// saved copy.
final legalDocumentProvider =
    FutureProvider.family<LegalDocumentContent, LegalDocument>(
      (ref, document) => ref.watch(legalRepositoryProvider).document(document),
    );

/// The Help & FAQ document.
final faqProvider = FutureProvider<FaqContent>(
  (ref) => ref.watch(legalRepositoryProvider).faq(),
);

/// The text for a document that could not be loaded.
String legalErrorMessage(Object? error) =>
    error is CustomerApiException && error.fromApi
    ? error.message
    : "We couldn't load this page. Check your connection and try again.";
