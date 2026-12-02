import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../shared/widgets/app_header_base.dart';

/// Shell module. F0 stub: hosts every module's `shellRoutes()` under the
/// header. Wave 3 adds the bottom navigation and the ShellBloc (balance,
/// unread counts, presence).
class ShellModule extends AppModule {
  const ShellModule();

  @override
  RouteBase? shell(List<RouteBase> children) => ShellRoute(
    builder: (context, state, child) => _ShellScaffold(child: child),
    routes: children,
  );
}

class _ShellScaffold extends StatelessWidget {
  const _ShellScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          AppHeaderBase(onLogoTap: () => context.go(AppRoutes.home)),
          Expanded(child: child),
        ],
      ),
    ),
  );
}
