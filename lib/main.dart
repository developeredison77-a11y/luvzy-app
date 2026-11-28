import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app/router/app_router.dart';
import 'app/theme/app_theme.dart';
import 'features/calls/presentation/widgets/incoming_call_host.dart';
import 'features/session/session_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: LuvzyApp()));
}

class LuvzyApp extends ConsumerStatefulWidget {
  const LuvzyApp({super.key});

  @override
  ConsumerState<LuvzyApp> createState() => _LuvzyAppState();
}

class _LuvzyAppState extends ConsumerState<LuvzyApp> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(sessionControllerProvider.notifier).bootstrap(),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'LUVZY',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    routerConfig: ref.watch(appRouterProvider),
    locale: const Locale('en'),
    supportedLocales: const [Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    builder: (context, child) =>
        IncomingCallHost(child: child ?? const SizedBox.shrink()),
  );
}
