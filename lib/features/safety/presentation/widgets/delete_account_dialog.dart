import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../data/safety_models.dart';
import '../../data/safety_repository.dart';
import '../state/safety_providers.dart';

/// Asks the member to type DELETE, then closes the account
/// (`POST /account/deletion`). Resolves to the server's confirmation message
/// once the account is closed, or null when the member cancelled (or was
/// signed out meanwhile). A refusal (a call in progress, a withdrawal pending)
/// stays in the dialog as an inline message.
Future<String?> showDeleteAccountDialog(BuildContext context) =>
    showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _DeleteAccountDialog(),
    );

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();
  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _confirmation = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _confirmation.dispose();
    _reason.dispose();
    super.dispose();
  }

  bool get _confirmed =>
      _confirmation.text.trim() == accountClosureConfirmation;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref
          .read(safetyRepositoryProvider)
          .closeAccount(reason: _reason.text);
      if (mounted) Navigator.pop(context, message);
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      if (error.isUnauthorized) {
        // Already signed out; the sign-in screen explains why.
        Navigator.pop(context);
        return;
      }
      setState(() {
        _busy = false;
        _error = safetyErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = EnglishText.instance;
    return AlertDialog(
      backgroundColor: AppTokens.surface2,
      title: Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your account will be closed and you will be signed out. Some records, such as your wallet history, are kept. You cannot close it while a call is in progress or a withdrawal is pending.',
              style: const TextStyle(color: AppTokens.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmation,
              enabled: !_busy,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: l10n.t('safety.delete_account.confirm_label', {
                  'word': accountClosureConfirmation,
                }),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              enabled: !_busy,
              maxLength: accountClosureReasonLimit,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'Why are you leaving?',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppTokens.danger),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        FilledButton(
          onPressed: _confirmed && !_busy ? _submit : null,
          style: FilledButton.styleFrom(backgroundColor: AppTokens.danger),
          child: Text(_busy ? 'Deleting…' : 'Delete account'),
        ),
      ],
    );
  }
}
