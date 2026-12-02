import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'legal_models.dart';

final legalRepositoryProvider = Provider<LegalRepository>(
  (ref) => LegalRepository(ref.watch(customerApiProvider)),
);

/// Public documents (`GET /documents/{document}`). They need no session, so
/// they can be read before signing in.
class LegalRepository {
  const LegalRepository(this._api);
  final CustomerApi _api;

  static const _unreadable = CustomerApiException(
    'The LUVZY service returned an unreadable response.',
  );

  Future<Map<String, Object?>> _data(LegalDocument document) async {
    final response = await _api.get(
      '/documents/${document.slug}',
      withAuth: false,
    );
    final data = response['data'];
    final meta = response['meta'];
    // Same check as the website: a document has a `data` object and a
    // `meta.locale`.
    if (data is! Map || meta is! Map || meta['locale'] is! String) {
      throw _unreadable;
    }
    return asMap(data);
  }

  /// The Terms of Service, Privacy Policy or Community Guidelines.
  Future<LegalDocumentContent> document(LegalDocument document) async {
    assert(document != LegalDocument.faq, 'Use faq() for the FAQ.');
    final content = LegalDocumentContent.fromJson(await _data(document));
    if (content.sections.isEmpty) throw _unreadable;
    return content;
  }

  Future<FaqContent> faq() async {
    final content = FaqContent.fromJson(await _data(LegalDocument.faq));
    if (content.faqs.isEmpty) throw _unreadable;
    return content;
  }
}
