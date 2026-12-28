import 'package:luvzy_app/modules/legal/domain/entities/legal_document.dart';
import 'package:luvzy_app/modules/legal/domain/repositories/legal_repository.dart';

/// Scriptable [LegalRepository].
class FakeLegalRepository implements LegalRepository {
  Future<LegalDocument> Function(LegalDocumentKind kind) onDocument =
      (_) async => testTerms;
  Future<void> Function(String version) onAccept = (_) async {};

  final requested = <LegalDocumentKind>[];
  final accepted = <String>[];
  Future<void> Function(String terms, String guidelines) onAcceptMember =
      (_, _) async {};
  final memberAccepted = <List<String>>[];

  @override
  Future<void> acceptMemberTerms({
    required String termsVersion,
    required String guidelinesVersion,
  }) {
    memberAccepted.add([termsVersion, guidelinesVersion]);
    return onAcceptMember(termsVersion, guidelinesVersion);
  }

  @override
  Future<LegalDocument> document(LegalDocumentKind kind) {
    requested.add(kind);
    return onDocument(kind);
  }

  @override
  Future<void> acceptHostTerms(String version) {
    accepted.add(version);
    return onAccept(version);
  }
}

const testTerms = LegalDocument(
  lastUpdated: '24 November 2026',
  hostTermsVersion: '2026-11-24',
  sections: [
    LegalSection(
      id: 'agreement',
      title: 'Agreement and service operator',
      paragraphs: ['These Terms of Service govern access to LUVZY.'],
    ),
    LegalSection(
      id: 'host-terms',
      title: 'Host Terms & Conditions',
      paragraphs: ['Hosts earn for time spent on paid calls.'],
      subsections: [
        LegalSection(
          id: 'host-conduct',
          title: 'Host conduct',
          bullets: ['Be respectful.'],
        ),
      ],
      note: 'The English text is binding.',
    ),
  ],
);

/// `GET /documents/{slug}` answers shaped like the backend's JSON files.
abstract final class LegalFixtures {
  static Map<String, Object?> terms({String version = '2026-11-24'}) => {
    'data': {
      'lastUpdated': '24 November 2026',
      'hostTermsVersion': version,
      'hostTermsSha256': 'abc',
      'sections': [
        {
          'id': 'agreement',
          'title': 'Agreement and service operator',
          'paragraphs': ['These Terms of Service govern access to LUVZY.'],
        },
        {
          'id': 'coins',
          'title': 'Coins',
          'paragraphs': ['Coins are a licence.'],
          'table': {
            'headers': ['Item', 'Rule'],
            'rows': [
              ['Purchase', 'Final'],
            ],
          },
        },
        {
          'id': 'host-terms',
          'title': 'Host Terms & Conditions',
          'paragraphs': ['Hosts earn for time spent on paid calls.'],
          'subsections': [
            {
              'id': 'host-conduct',
              'title': 'Host conduct',
              'bullets': ['Be respectful.'],
            },
          ],
          'note': 'The English text is binding.',
        },
      ],
    },
    'meta': {
      'document': 'terms-of-service',
      'locale': 'en',
      'host_terms': {'version': version, 'sha256': 'abc'},
    },
  };

  static Map<String, Object?> privacy() => {
    'data': {
      'meta': {
        'app': 'LUVZY',
        'lastUpdated': '24 November 2026',
        'operator': '[INSERT LEGAL ENTITY]',
      },
      'sections': [
        {
          'id': 'who-we-are',
          'title': 'Who we are',
          'paragraphs': ['LUVZY is a dating platform.'],
          'reviewNote': 'Replace the operator before launch.',
        },
        {
          'id': 'information-we-collect',
          'title': 'Information we collect',
          'table': {
            'headers': ['Category', 'Examples', 'Why it is used'],
            'rows': [
              ['Account', 'Phone number', 'Sign-in'],
            ],
          },
        },
      ],
    },
    'meta': {'document': 'privacy-policy', 'locale': 'en', 'host_terms': null},
  };

  static Map<String, Object?> guidelines() => {
    'data': {
      'title': 'Community Guidelines',
      'lastUpdated': '13 November 2026',
      'status': 'Draft',
      'sections': [
        {
          'id': 'everyone-is-an-adult',
          'title': 'Adults only: 18+ eligibility',
          'tag': 'Eligibility',
          'intro': 'LUVZY is intended exclusively for adults.',
          'bullets': ['Use your correct age.'],
          'callout': 'Report anyone under 18.',
        },
      ],
    },
    'meta': {
      'document': 'community-guidelines',
      'locale': 'en',
      'host_terms': null,
    },
  };
}
