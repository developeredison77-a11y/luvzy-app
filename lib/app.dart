import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/api/media_auth.dart';
import 'core/composition/app_module.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/navigation/app_back_handler.dart';
import 'core/navigation/app_navigator.dart';
import 'injection_container.dart';
import 'modules/modules.dart';
import 'shared/style/app_theme.dart';
import 'shared/widgets/app_header_base.dart';

/// The LUVZY app: dark Quicksand theme, English copy, router built from
/// [modules], app-scoped blocs from each module's `rootProviders`.
class LuvzyApp extends StatefulWidget {
  const LuvzyApp({this.modules = appModules, super.key});

  final List<AppModule> modules;

  @override
  State<LuvzyApp> createState() => _LuvzyAppState();
}

class _LuvzyAppState extends State<LuvzyApp> {
  late final AppNavigator _navigator = sl<AppNavigator>();
  late final List<BlocProvider> _providers = [
    for (final module in widget.modules) ...module.rootProviders(),
  ];

  @override
  Widget build(BuildContext context) => RepositoryProvider<MediaAuth>.value(
    value: sl<MediaAuth>(),
    child: MultiBlocProvider(
      providers: _providers,
      child: MaterialApp.router(
        title: LuvzyWordmark.brand,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: _navigator.router,
        onNavigationNotification: AppBackHandler.onNavigationNotification,
        builder: (context, child) {
          var wrapped = child ?? const SizedBox.shrink();
          for (final module in widget.modules.reversed) {
            wrapped = module.wrapApp(wrapped, _navigator);
          }
          return AppBackHandler(
            router: _navigator.router,
            navigatorKey: _navigator.navigatorKey,
            blockers: _navigator.backBlockers,
            child: wrapped,
          );
        },
      ),
    ),
  );
}
