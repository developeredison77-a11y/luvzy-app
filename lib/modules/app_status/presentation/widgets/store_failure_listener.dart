import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../gate/presentation/bloc/app_status_bloc.dart';
import '../../gate/presentation/bloc/app_status_state.dart';

/// Shows a toast each time opening the store failed.
class StoreFailureListener extends StatelessWidget {
  const StoreFailureListener({
    required this.child,
    this.toastContext,
    super.key,
  });

  final Widget child;

  /// Context for the toast overlay when the listener sits above the
  /// navigator; defaults to the listener's own.
  final BuildContext? Function()? toastContext;

  static int failuresOf(AppStatusState state) => switch (state) {
    AppStatusOptionalUpdate(:final storeFailures) => storeFailures,
    AppStatusBlocked(:final storeFailures) => storeFailures,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) =>
      BlocListener<AppStatusBloc, AppStatusState>(
        listenWhen: (previous, current) =>
            failuresOf(current) > failuresOf(previous),
        listener: (context, state) {
          final target = toastContext?.call() ?? context;
          AppToast.error(target, appText.appStatusStoreUnavailable);
        },
        child: child,
      );
}
