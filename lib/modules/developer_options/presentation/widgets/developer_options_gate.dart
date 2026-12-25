import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/navigation/app_back_handler.dart';
import '../../../../core/text/text.dart';
import '../../../../shared/style/app_colors.dart';
import '../../../../shared/style/app_dimens.dart';
import '../../../../shared/style/glass.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/style/text_styles.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../bloc/developer_options_bloc.dart';
import '../bloc/developer_options_event.dart';
import '../bloc/developer_options_state.dart';

/// Covers the whole app with a blocking popup while Developer Options are on.
/// Sits above the router (`AppModule.wrapApp`), so it builds its own barrier
/// and card instead of using a dialog route (there is no Navigator or
/// Overlay up here). The system Back button does nothing while it shows.
class DeveloperOptionsGate extends StatefulWidget {
  const DeveloperOptionsGate({
    required this.backBlockers,
    required this.child,
    super.key,
  });

  final AppBackBlockers backBlockers;
  final Widget child;

  @override
  State<DeveloperOptionsGate> createState() => _DeveloperOptionsGateState();
}

class _DeveloperOptionsGateState extends State<DeveloperOptionsGate> {
  VoidCallback? _removeBackBlocker;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<DeveloperOptionsBloc>();
    _removeBackBlocker = widget.backBlockers.add(() => bloc.state.blocked);
  }

  @override
  void dispose() {
    _removeBackBlocker?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DeveloperOptionsBloc, DeveloperOptionsState>(
        buildWhen: (previous, current) => previous.blocked != current.blocked,
        builder: (context, state) {
          final blocked = state.blocked;
          return Stack(
            fit: StackFit.expand,
            children: [
              // The app stays mounted (a call page keeps its state), but
              // nothing under the popup can be tapped, focused or read.
              ExcludeFocus(
                excluding: blocked,
                child: ExcludeSemantics(
                  excluding: blocked,
                  child: IgnorePointer(ignoring: blocked, child: widget.child),
                ),
              ),
              if (blocked) const _DeveloperOptionsPopup(),
            ],
          );
        },
      );
}

class _DeveloperOptionsPopup extends StatelessWidget {
  const _DeveloperOptionsPopup();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bloc = context.read<DeveloperOptionsBloc>();
    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          dismissible: false,
          color: Palette.background.withValues(alpha: 0.95),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.pagePadding + 4),
              child: Semantics(
                scopesRoute: true,
                explicitChildNodes: true,
                namesRoute: true,
                label: appText.developerOptionsTitle,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Material(
                    color: Colors.transparent,
                    child: DecoratedBox(
                      decoration: Glass.decoration(
                        radius: Glass.sheetRadius,
                        borderColor: Glass.borderStrong,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: DecoratedBox(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: Palette.gradient,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Icon(
                                    Icons.developer_mode_rounded,
                                    size: 32,
                                    color: Palette.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              appText.developerOptionsTitle,
                              textAlign: TextAlign.center,
                              style: Styles.quicksand20Bold.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              appText.developerOptionsMessage,
                              textAlign: TextAlign.center,
                              style: Styles.quicksand15Medium.copyWith(
                                color: colors.textMuted,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 24),
                            ConfirmDialogActions(
                              confirm: appText.developerOptionsOpenSettings,
                              confirmIcon: Icons.settings_rounded,
                              cancel: appText.developerOptionsCloseApp,
                              onConfirm: () => bloc.add(
                                const DeveloperOptionsOpenSettingsTapped(),
                              ),
                              onCancel: () => bloc.add(
                                const DeveloperOptionsCloseAppTapped(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
