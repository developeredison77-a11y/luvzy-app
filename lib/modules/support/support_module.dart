import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'data/datasources/support_remote_data_source.dart';
import 'data/repositories/support_repository_impl.dart';
import 'domain/repositories/support_repository.dart';
import 'domain/usecases/create_support_request.dart';
import 'domain/usecases/get_faq.dart';
import 'domain/usecases/get_support_requests.dart';
import 'domain/usecases/get_support_thread.dart';
import 'domain/usecases/mark_support_request_read.dart';
import 'domain/usecases/send_support_message.dart';
import 'domain/usecases/watch_support_changes.dart';
import 'help/presentation/bloc/help_bloc.dart';
import 'help/presentation/bloc/help_event.dart';
import 'help/presentation/pages/help_page.dart';
import 'new_request/presentation/bloc/new_support_request_bloc.dart';
import 'new_request/presentation/pages/new_support_request_page.dart';
import 'requests/presentation/bloc/support_requests_bloc.dart';
import 'requests/presentation/bloc/support_requests_event.dart';
import 'requests/presentation/pages/support_requests_page.dart';
import 'thread/presentation/bloc/support_thread_bloc.dart';
import 'thread/presentation/bloc/support_thread_event.dart';
import 'thread/presentation/pages/support_thread_page.dart';

/// Support module: Help & FAQ (public) and the member's contact requests
/// with the LUVZY team. Open to members waiting for verification or for
/// Host Terms (the backend allows support for them).
class SupportModule extends AppModule {
  const SupportModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => SupportRemoteDataSource(sl()))
      ..registerLazySingleton<SupportRepository>(
        () => SupportRepositoryImpl(sl(), sl(), sl()),
      )
      ..registerLazySingleton(() => GetFaq(sl()))
      ..registerLazySingleton(() => GetSupportRequests(sl()))
      ..registerLazySingleton(() => CreateSupportRequest(sl()))
      ..registerLazySingleton(() => GetSupportThread(sl()))
      ..registerLazySingleton(() => SendSupportMessage(sl()))
      ..registerLazySingleton(() => MarkSupportRequestRead(sl()))
      ..registerLazySingleton(() => WatchSupportChanges(sl()))
      ..registerFactory(() => HelpBloc(getFaq: sl()))
      ..registerFactory(
        () => SupportRequestsBloc(getRequests: sl(), watchChanges: sl()),
      )
      ..registerFactory(() => NewSupportRequestBloc(createRequest: sl()))
      ..registerFactory(
        () => SupportThreadBloc(
          getThread: sl(),
          sendMessage: sl(),
          markRead: sl(),
          watchChanges: sl(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.help,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<HelpBloc>()..add(const HelpStarted()),
        child: const HelpPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.supportRequests,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<SupportRequestsBloc>()..add(const SupportRequestsStarted()),
        child: const SupportRequestsPage(),
      ),
    ),
    // Literal path before the `:reference` route.
    GoRoute(
      path: AppRoutes.newSupportRequest,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<NewSupportRequestBloc>(),
        child: const NewSupportRequestPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.supportThread,
      builder: (context, state) {
        final reference = state.pathParameters[AppRoutes.referenceParam] ?? '';
        return BlocProvider(
          key: ValueKey(reference),
          create: (_) =>
              sl<SupportThreadBloc>()..add(SupportThreadStarted(reference)),
          child: const SupportThreadPage(),
        );
      },
    ),
  ];
}
