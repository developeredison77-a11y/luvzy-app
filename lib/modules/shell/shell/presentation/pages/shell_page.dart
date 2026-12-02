import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../bloc/shell_bloc.dart';
import '../bloc/shell_state.dart';
import '../widgets/shell_header.dart';
import '../widgets/shell_nav_bar.dart';
import '../widgets/shell_tabs.dart';

/// The signed-in frame: header on top, the current tab's page ([child]) and
/// the bottom navigation. [location] is the router's current path.
class ShellPage extends StatelessWidget {
  const ShellPage({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) => BlocConsumer<ShellBloc, ShellState>(
    listenWhen: (previous, next) => next is ShellPresenceFailed,
    listener: (context, state) {
      if (state is ShellPresenceFailed) {
        AppToast.error(context, appText.failureMessage(state.failure));
      }
    },
    builder: (context, state) => Scaffold(
      backgroundColor: AppColors.of(context).background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ShellHeader(state: state),
            Expanded(child: child),
          ],
        ),
      ),
      bottomNavigationBar: ShellNavBar(
        selected: selectedShellTab(location),
        unreadChats: state is ShellReady ? state.unreadChats : 0,
        onSelected: context.go,
      ),
    ),
  );
}
