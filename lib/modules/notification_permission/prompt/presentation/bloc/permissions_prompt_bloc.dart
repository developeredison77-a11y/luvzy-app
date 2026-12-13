import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/app_permission.dart';
import '../../../domain/entities/missing_permission.dart';
import '../../../domain/usecases/get_missing_permissions.dart';
import '../../../domain/usecases/open_app_permission_settings.dart';
import '../../../domain/usecases/request_app_permission.dart';
import 'permissions_prompt_event.dart';
import 'permissions_prompt_state.dart';

/// The branded permissions page: lists every permission that is still off.
/// A row's button shows the system prompt; when the system will not ask any
/// more (permanently denied, or already asked on this page) or the access is
/// a special one (Picture-in-picture, full-screen calls) it opens the phone
/// settings instead. Coming back to the app re-checks everything, drops what
/// is on now and closes the page when nothing is left. Nothing here blocks
/// the app: "Not now" always closes it.
class PermissionsPromptBloc
    extends Bloc<PermissionsPromptEvent, PermissionsPromptState> {
  PermissionsPromptBloc({
    required GetMissingPermissions getMissing,
    required RequestAppPermission requestPermission,
    required OpenAppPermissionSettings openSettings,
  }) : _getMissing = getMissing,
       _requestPermission = requestPermission,
       _openSettings = openSettings,
       super(const PermissionsPromptInitial()) {
    on<PermissionsPromptStarted>(_onStarted);
    on<PermissionsPromptResumed>(_onResumed);
    on<PermissionsPromptAllowPressed>(_onAllow);
    on<PermissionsPromptDeclined>(_onDeclined);
  }

  final GetMissingPermissions _getMissing;
  final RequestAppPermission _requestPermission;
  final OpenAppPermissionSettings _openSettings;

  /// Asked on this page already: if still off, the system probably shows no
  /// prompt any more, so the next press opens the phone settings.
  final _asked = <AppPermission>{};

  Future<void> _onStarted(
    PermissionsPromptStarted event,
    Emitter<PermissionsPromptState> emit,
  ) => _refresh(emit);

  Future<void> _onResumed(
    PermissionsPromptResumed event,
    Emitter<PermissionsPromptState> emit,
  ) async {
    // The system prompt also pauses the app; its own request refreshes.
    if (state is! PermissionsPromptReady) return;
    await _refresh(emit);
  }

  Future<void> _onAllow(
    PermissionsPromptAllowPressed event,
    Emitter<PermissionsPromptState> emit,
  ) async {
    final current = state;
    if (current is! PermissionsPromptReady) return;
    final row = current.rows
        .where((row) => row.permission == event.permission)
        .firstOrNull;
    if (row == null) return;
    if (row.opensSettings) {
      await _openSettings(row.permission);
      return;
    }
    _asked.add(row.permission);
    emit(PermissionsPromptRequesting(current.rows, row.permission));
    await _requestPermission(row.permission);
    if (isClosed) return;
    await _refresh(emit);
  }

  void _onDeclined(
    PermissionsPromptDeclined event,
    Emitter<PermissionsPromptState> emit,
  ) {
    if (state is PermissionsPromptRequesting) return;
    emit(const PermissionsPromptDone(allOn: false));
  }

  Future<void> _refresh(Emitter<PermissionsPromptState> emit) async {
    final List<MissingPermission> missing;
    try {
      missing = await _getMissing();
    } on MemberRoleUnknown {
      // Nothing to show or change: keep what is on screen, or close.
      if (state is PermissionsPromptInitial && !isClosed) {
        emit(const PermissionsPromptDone(allOn: false));
      }
      return;
    }
    if (isClosed) return;
    if (missing.isEmpty) return emit(const PermissionsPromptDone(allOn: true));
    emit(PermissionsPromptReady([for (final item in missing) _row(item)]));
  }

  PermissionPromptRow _row(MissingPermission item) => PermissionPromptRow(
    item.permission,
    opensSettings:
        item.permission.opensSettings ||
        item.blocked ||
        _asked.contains(item.permission),
  );
}
