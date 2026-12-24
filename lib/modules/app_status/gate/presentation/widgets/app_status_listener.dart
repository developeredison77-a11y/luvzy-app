import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/navigation/app_navigator.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../presentation/widgets/store_failure_listener.dart';
import '../bloc/app_status_bloc.dart';
import '../bloc/app_status_event.dart';
import '../bloc/app_status_state.dart';

/// Re-runs the router's redirects whenever the app status changes and shows
/// the optional-update dialog. Sits above the router (`AppModule.wrapApp`).
class AppStatusListener extends StatefulWidget {
  const AppStatusListener({
    required this.navigator,
    required this.child,
    super.key,
  });

  final AppNavigator navigator;
  final Widget child;

  @override
  State<AppStatusListener> createState() => _AppStatusListenerState();
}

class _AppStatusListenerState extends State<AppStatusListener> {
  bool _dialogOpen = false;
  Route<void>? _dialogRoute;

  BuildContext? _navigatorContext() =>
      widget.navigator.navigatorKey.currentContext;

  void _onChanged(BuildContext context, AppStatusState state) {
    widget.navigator.refresh();
    if (state is AppStatusOptionalUpdate) {
      if (!_dialogOpen) {
        _showUpdateDialog(context.read<AppStatusBloc>(), state, retry: true);
      }
    } else {
      _closeUpdateDialog();
    }
  }

  /// Removes only the update dialog's own route, so a live call page that
  /// may sit above it is never popped.
  void _closeUpdateDialog() {
    final route = _dialogRoute;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  void _showUpdateDialog(
    AppStatusBloc bloc,
    AppStatusOptionalUpdate state, {
    required bool retry,
  }) {
    final navigatorContext = _navigatorContext();
    if (navigatorContext == null) {
      // The router is not built yet: try once after the next frame.
      if (retry) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              bloc.state is AppStatusOptionalUpdate &&
              !_dialogOpen) {
            _showUpdateDialog(
              bloc,
              bloc.state as AppStatusOptionalUpdate,
              retry: false,
            );
          }
        });
      }
      return;
    }
    _dialogOpen = true;
    final block = state.block;
    showDialog<void>(
      context: navigatorContext,
      barrierDismissible: false,
      builder: (dialogContext) {
        _dialogRoute = ModalRoute.of(dialogContext) as Route<void>?;
        return AlertDialog(
          scrollable: true,
          title: Text(appText.appStatusOptionalUpdateTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                block.message ??
                    appText.appStatusOptionalUpdateMessage(block.latestVersion),
              ),
              const SizedBox(height: 24),
              ConfirmDialogActions(
                cancel: appText.appStatusLater,
                confirm: appText.appStatusUpdateNow,
                onCancel: () => Navigator.pop(dialogContext),
                onConfirm: () => bloc.add(const AppStatusStoreOpenRequested()),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      _dialogOpen = false;
      _dialogRoute = null;
      // Closed by Later or Back: postpone this version (no-op when the
      // update is gone already).
      if (bloc.state is AppStatusOptionalUpdate) {
        bloc.add(const AppStatusLaterTapped());
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<AppStatusBloc, AppStatusState>(
        listener: _onChanged,
        child: StoreFailureListener(
          toastContext: _navigatorContext,
          child: widget.child,
        ),
      );
}
