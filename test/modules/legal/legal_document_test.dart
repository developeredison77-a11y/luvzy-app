import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/legal/data/datasources/legal_remote_data_source.dart';
import 'package:luvzy_app/modules/legal/data/models/legal_document_model.dart';
import 'package:luvzy_app/modules/legal/data/repositories/legal_repository_impl.dart';
import 'package:luvzy_app/modules/legal/document/presentation/bloc/legal_document_bloc.dart';
import 'package:luvzy_app/modules/legal/document/presentation/bloc/legal_document_event.dart';
import 'package:luvzy_app/modules/legal/document/presentation/bloc/legal_document_state.dart';
import 'package:luvzy_app/modules/legal/document/presentation/pages/legal_document_page.dart';
import 'package:luvzy_app/modules/legal/domain/entities/legal_document.dart';
import 'package:luvzy_app/modules/legal/domain/usecases/get_legal_document.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/memory_token_store.dart';
import '../../fakes/legal/fake_legal_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('LegalDocumentModel', () {
    test('Terms: sections, table, subsections and the Host Terms version', () {
      final document = LegalDocumentModel.fromResponse(LegalFixtures.terms())!;
      expect(document.lastUpdated, '24 November 2026');
      expect(document.hostTermsVersion, '2026-11-24');
      expect(document.sections.map((s) => s.id), [
        'agreement',
        'coins',
        'host-terms',
      ]);
      expect(
        document.sections[1].table,
        const LegalTable(
          headers: ['Item', 'Rule'],
          rows: [
            ['Purchase', 'Final'],
          ],
        ),
      );
      final host = document.hostTermsSections.single;
      expect(host.subsections.single.bullets, ['Be respectful.']);
      expect(host.note, 'The English text is binding.');
    });

    test('Privacy Policy: date under meta; review notes are not shown', () {
      final document = LegalDocumentModel.fromResponse(
        LegalFixtures.privacy(),
      )!;
      expect(document.lastUpdated, '24 November 2026');
      expect(document.hostTermsVersion, isNull);
      expect(document.sections.first.paragraphs, [
        'LUVZY is a dating platform.',
      ]);
      expect(document.sections.first.note, isNull);
      expect(document.hostTermsSections, document.sections);
    });

    test('Guidelines: tag, intro, bullets and callout', () {
      final section = LegalDocumentModel.fromResponse(
        LegalFixtures.guidelines(),
      )!.sections.single;
      expect(section.tag, 'Eligibility');
      expect(section.intro, 'LUVZY is intended exclusively for adults.');
      expect(section.callout, 'Report anyone under 18.');
    });

    test('an answer without sections is unreadable', () {
      expect(LegalDocumentModel.fromResponse({'data': []}), isNull);
      expect(
        LegalDocumentModel.fromResponse({
          'data': {'sections': []},
        }),
        isNull,
      );
    });
  });

  group('repository', () {
    late FakeHttpAdapter adapter;
    late LegalRepositoryImpl repository;

    setUp(() {
      ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
      adapter = FakeHttpAdapter();
      repository = LegalRepositoryImpl(
        LegalRemoteDataSource(
          // Signed out: documents need no token.
          testClient(adapter, tokens: MemoryTokenStore()),
        ),
      );
    });

    test('documents are public and use the website slugs', () async {
      adapter
        ..reply(
          'GET',
          '/documents/terms-of-service',
          200,
          LegalFixtures.terms(),
        )
        ..reply(
          'GET',
          '/documents/privacy-policy',
          200,
          LegalFixtures.privacy(),
        )
        ..reply(
          'GET',
          '/documents/community-guidelines',
          200,
          LegalFixtures.guidelines(),
        )
        ..reply(
          'GET',
          '/documents/child-safety-standards',
          200,
          LegalFixtures.guidelines(),
        );
      for (final kind in LegalDocumentKind.values) {
        await repository.document(kind);
      }
      expect(adapter.requests.map((r) => r.path), [
        '/documents/terms-of-service',
        '/documents/privacy-policy',
        '/documents/community-guidelines',
        '/documents/child-safety-standards',
      ]);
      expect(
        adapter.requests.every((r) => !r.headers.containsKey('authorization')),
        isTrue,
      );
    });

    test('an unreadable document or a 404 is a failure', () async {
      adapter
        ..reply('GET', '/documents/terms-of-service', 200, {'data': {}})
        ..reply('GET', '/documents/privacy-policy', 404, {
          'message': 'Not found.',
        });
      await expectLater(
        repository.document(LegalDocumentKind.terms),
        throwsA(
          isA<Failure>().having((f) => f.kind, 'kind', FailureKind.badResponse),
        ),
      );
      await expectLater(
        repository.document(LegalDocumentKind.privacy),
        throwsA(
          isA<Failure>().having((f) => f.kind, 'kind', FailureKind.notFound),
        ),
      );
    });

    test('Host Terms acceptance sends the version and accepted', () async {
      final signedIn = FakeHttpAdapter()
        ..reply('POST', '/host-terms/acceptance', 200, {
          'host_terms': {'status': 'accepted', 'current_version': 'v2'},
        });
      await LegalRepositoryImpl(
        LegalRemoteDataSource(testClient(signedIn)),
      ).acceptHostTerms('v2');
      final sent = signedIn.requests.single;
      expect(sent.json, {'version': 'v2', 'accepted': true});
      expect(sent.headers['authorization'], 'Bearer test-token');
    });
  });

  group('LegalDocumentBloc', () {
    late FakeLegalRepository repository;

    setUp(() => repository = FakeLegalRepository());

    LegalDocumentBloc build() =>
        LegalDocumentBloc(getLegalDocument: GetLegalDocument(repository));

    test('loads the document', () async {
      final bloc = build();
      addTearDown(bloc.close);
      bloc.add(const LegalDocumentStarted(LegalDocumentKind.privacy));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const LegalDocumentLoading(),
          const LegalDocumentLoaded(testTerms),
        ]),
      );
      expect(repository.requested, [LegalDocumentKind.privacy]);
    });

    test('an error, then Retry loads it', () async {
      var fail = true;
      repository.onDocument = (_) async {
        if (fail) throw const Failure(FailureKind.network);
        return testTerms;
      };
      final bloc = build();
      addTearDown(bloc.close);
      bloc.add(const LegalDocumentStarted(LegalDocumentKind.terms));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const LegalDocumentLoading(),
          const LegalDocumentLoadFailure(Failure(FailureKind.network)),
        ]),
      );
      fail = false;
      bloc.add(const LegalDocumentStarted(LegalDocumentKind.terms));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          const LegalDocumentLoading(),
          const LegalDocumentLoaded(testTerms),
        ]),
      );
    });

    test('a failed refresh keeps the copy already shown', () async {
      final bloc = build();
      addTearDown(bloc.close);
      bloc.add(const LegalDocumentStarted(LegalDocumentKind.terms));
      await bloc.stream.firstWhere((s) => s is LegalDocumentLoaded);
      repository.onDocument = (_) async =>
          throw const Failure(FailureKind.timeout);
      bloc.add(const LegalDocumentRefreshRequested());
      await expectLater(
        bloc.stream,
        emits(
          const LegalDocumentStale(testTerms, Failure(FailureKind.timeout)),
        ),
      );
    });
  });

  group('LegalDocumentPage', () {
    Future<FakeLegalRepository> pumpPage(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
      Future<LegalDocument> Function(LegalDocumentKind)? onDocument,
    }) async {
      final repository = FakeLegalRepository();
      if (onDocument != null) repository.onDocument = onDocument;
      await pumpApp(
        tester,
        BlocProvider(
          create: (_) =>
              LegalDocumentBloc(getLegalDocument: GetLegalDocument(repository))
                ..add(const LegalDocumentStarted(LegalDocumentKind.terms)),
          child: const LegalDocumentPage(kind: LegalDocumentKind.terms),
        ),
        locale: locale,
        scaffold: false,
      );
      return repository;
    }

    testWidgets('shows the server text as received', (tester) async {
      await pumpPage(tester);
      await tester.pumpAndSettle();
      expect(find.text('Terms of Service'), findsWidgets);
      expect(find.text('Last updated: 24 November 2026'), findsOneWidget);
      expect(find.text('Agreement and service operator'), findsOneWidget);
      expect(find.text('Host conduct'), findsOneWidget);
    });

    testWidgets('an error offers Retry, which loads the document', (
      tester,
    ) async {
      var fail = true;
      await pumpPage(
        tester,
        onDocument: (_) async {
          if (fail) throw const SocketException('offline');
          return testTerms;
        },
      );
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load this page"), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Agreement and service operator'), findsOneWidget);
    });

    testWidgets('page copy stays English for a non-English device locale', (
      tester,
    ) async {
      await pumpPage(tester, locale: const Locale('ml'));
      await tester.pumpAndSettle();
      expect(find.text('Terms of Service'), findsWidgets);
      expect(find.text('Agreement and service operator'), findsOneWidget);
    });
  });
}
