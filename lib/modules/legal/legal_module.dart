import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../core/navigation/app_navigator.dart';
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
import 'domain/usecases/accept_member_terms.dart';
import 'domain/usecases/get_legal_document.dart';
import 'host_terms/presentation/bloc/host_terms_bloc.dart';
import 'host_terms/presentation/bloc/host_terms_event.dart';
import 'host_terms/presentation/pages/host_terms_page.dart';
import 'member_terms/presentation/bloc/member_terms_bloc.dart';
import 'member_terms/presentation/pages/member_terms_page.dart';
import 'member_terms/presentation/widgets/member_terms_host.dart';

/// Legal pages (Terms of Service, Privacy Policy, Community Guidelines,
/// Child Safety Standards; public, the website's paths), the Host Terms
/// acceptance page (the auth gate's target for a host who must accept them)
/// and the member's Terms and Guidelines prompt.
class LegalModule extends AppModule {
  const LegalModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => LegalRemoteDataSource(sl()))
      ..registerLazySingleton<LegalRepository>(() => LegalRepositoryImpl(sl()))
      ..registerLazySingleton(() => GetLegalDocument(sl()))
      ..registerLazySingleton(() => AcceptHostTerms(sl()))
      ..registerLazySingleton(() => AcceptMemberTerms(sl()))
      ..registerFactory(
        () => MemberTermsBloc(
          acceptTerms: sl(),
          refreshSession: sl(),
          watchSessionChanges: sl(),
          callActivity: () => sl<CallActivity>(),
        ),
      )
      ..registerFactory(() => LegalDocumentBloc(getLegalDocument: sl()))
      ..registerFactory(
        () => HostTermsBloc(
          getLegalDocument: sl(),
          acceptHostTerms: sl(),
          acceptMemberTerms: sl(),
          refreshSession: sl(),
          signOut: sl(),
        ),
      );
  }

  @override
  List<BlocProvider> rootProviders() => [
    BlocProvider<MemberTermsBloc>(create: (_) => sl<MemberTermsBloc>()),
  ];

  @override
  Widget wrapApp(Widget child, AppNavigator navigator) =>
      MemberTermsHost(navigator: navigator, child: child);

  @override
  List<RouteBase> routes() => [
    for (final (path, kind) in const [
      (AppRoutes.terms, LegalDocumentKind.terms),
      (AppRoutes.privacy, LegalDocumentKind.privacy),
      (AppRoutes.guidelines, LegalDocumentKind.guidelines),
      (AppRoutes.childSafety, LegalDocumentKind.childSafety),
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
      path: AppRoutes.memberTerms,
      builder: (context, state) => const MemberTermsPage(),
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
