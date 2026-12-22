import 'package:flutter/material.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import 'call_alerts_sheet.dart';

/// Tells a girl why she cannot go online yet (the server's
/// `ring_device_required` refusal, worded by its `reason`) and offers the
/// call checklist. True when she opened the checklist and came back, so the
/// caller may try to go online once more; false when she dismissed it.
Future<bool> promptRingDeviceRequired(
  BuildContext context,
  Failure failure, {
  Future<void> Function(BuildContext context)? openChecklist,
}) async {
  final l10n = appText;
  final open = await showConfirmDialog(
    context,
    title: l10n.presenceCheckSetup,
    message: l10n.ringDeviceRequiredMessage(failure.reason),
    confirm: l10n.presenceCheckSetup,
    confirmIcon: Icons.notifications_active_rounded,
  );
  if (open != true || !context.mounted) return false;
  await (openChecklist ?? showCallChecklistSheet)(context);
  return context.mounted;
}

final Expando<bool> _retrying = Expando<bool>('ring device retry');

/// Handles a `ring_device_required` refusal for the screen owned by [owner]
/// (its bloc). First refusal: explain it and open the checklist, then call
/// [retry] once. A refusal that follows that retry, or one the member
/// dismisses, only goes to [fallback] (a toast), so it never loops by itself.
Future<void> handleRingDeviceRequired(
  BuildContext context,
  Object owner,
  Failure failure, {
  required VoidCallback retry,
  required VoidCallback fallback,
  Future<void> Function(BuildContext context)? openChecklist,
}) async {
  if (_retrying[owner] == true) {
    _retrying[owner] = false;
    fallback();
    return;
  }
  final checked = await promptRingDeviceRequired(
    context,
    failure,
    openChecklist: openChecklist,
  );
  if (!checked) {
    fallback();
    return;
  }
  _retrying[owner] = true;
  retry();
}

/// Forgets a pending retry once going online worked.
void ringDeviceRetryDone(Object owner) => _retrying[owner] = false;

/// Call for every failed presence change: a failure that is not the ring
/// device refusal (a network error after the retry, say) ends the pending
/// retry, so the next real refusal is explained again instead of only toasted.
void ringDeviceRetryFailed(Object owner, Failure failure) {
  if (failure.code != 'ring_device_required') _retrying[owner] = false;
}
