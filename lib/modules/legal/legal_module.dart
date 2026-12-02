import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'data/datasources/legal_remote_data_source.dart';
import 'data/repositories/legal_repository_impl.dart';
import 'document/presentation/bloc/legal_document_bloc.dart';
import 'document/presentation/bloc/legal_document_event.dart';
import 'document/presentation/pages/legal_document_page.dart';
import 'domain/entities/legal_document.dart';
import 'domain/repositories/legal_repository.dart';
import 'domain/usecases/accept_host_terms.dart';
import 'domain/usecases/get_legal_document.dart';
import 'host_terms/presentation/bloc/host_terms_bloc.dart';
import 'host_terms/presentation/bloc/host_terms_event.dart';
import 'host_terms/presentation/pages/host_terms_page.dart';

/// Legal pages (Terms of Service, Privacy Policy, Community Guidelines;
/// public, the website's paths) and the Host Terms acceptance page (the
/// auth gate's target for a host who must accept them).
class LegalModule extends AppModule {
  const LegalModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => LegalRemoteDataSource(sl()))
      ..registerLazySingleton<LegalRepository>(() => LegalRepositoryImpl(sl()))
      ..registerLazySingleton(() => GetLegalDocument(sl()))
      ..registerLazySingleton(() => AcceptHostTerms(sl()))
      ..registerFactory(() => LegalDocumentBloc(getLegalDocument: sl()))
      ..registerFactory(
        () => HostTermsBloc(
          getLegalDocument: sl(),
          acceptHostTerms: sl(),
          refreshSession: sl(),
          signOut: sl(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    for (final (path, kind) in const [
      (AppRoutes.terms, LegalDocumentKind.terms),
      (AppRoutes.privacy, LegalDocumentKind.privacy),
      (AppRoutes.guidelines, LegalDocumentKind.guidelines),
    ])
      GoRoute(
        path: path,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              sl<LegalDocumentBloc>()..add(LegalDocumentStarted(kind)),
          child: LegalDocumentPage(kind: kind),
        ),
      ),
    GoRoute(
      path: AppRoutes.hostTerms,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<HostTermsBloc>()..add(const HostTermsStarted()),
        child: const HostTermsPage(),
      ),
    ),
  ];
}
