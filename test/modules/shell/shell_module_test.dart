// Composition of the Shell and Home modules inside the real module list:
// their blocs resolve from the service locator and /home has a route.
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/modules.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await initDependencyInjection(
      env: const AppEnv(apiBaseUrl: 'https://api.test'),
    );
  });

  tearDown(resetServiceLocator);

  test('the shell and home blocs resolve, a new one each time', () async {
    final shell = sl<ShellBloc>();
    final home = sl<HomeBloc>();
    final rail = sl<StoriesRailBloc>();
    expect(identical(sl<ShellBloc>(), shell), isFalse);
    expect(identical(sl<HomeBloc>(), home), isFalse);
    await shell.close();
    await home.close();
    await rail.close();
  });

  test('/home has exactly one route, inside the shell', () {
    final homeRoutes = [
      for (final module in appModules)
        for (final route in module.shellRoutes())
          if (route is GoRoute && route.path == AppRoutes.home) route,
    ];
    expect(homeRoutes, hasLength(1));
    // No module offers a top-level /home that would escape the shell.
    for (final module in appModules) {
      for (final route in module.routes()) {
        expect(route is GoRoute && route.path == AppRoutes.home, isFalse);
      }
    }
    final shell = [
      for (final module in appModules)
        ?module.shell([for (final m in appModules) ...m.shellRoutes()]),
    ];
    expect(shell, hasLength(1));
    expect(shell.single, isA<ShellRoute>());
  });
}
