import 'package:flutter/material.dart';

import '../../../../core/constants/app_tokens.dart';

/// Asks how far to block [name]: messages only (`chat`) or on LUVZY (`all`).
/// Nothing is chosen up front, so a block is always a deliberate pick.
/// [onConfirm] sends the block and returns an error message to show in the
/// dialog, or null when it worked (the dialog then closes and returns the
/// chosen scope). Returns null when the member cancelled.
Future<String?> showChatBlockDialog(
  BuildContext context, {
  required String name,
  required Future<String?> Function(String scope) onConfirm,
}) => showDialog<String>(
  context: context,
  builder: (context) => _ChatBlockDialog(name: name, onConfirm: onConfirm),
);

class _ChatBlockDialog extends StatefulWidget {
  const _ChatBlockDialog({required this.name, required this.onConfirm});
  final String name;
  final Future<String?> Function(String scope) onConfirm;
  @override
  State<_ChatBlockDialog> createState() => _ChatBlockDialogState();
}

class _ChatBlockDialogState extends State<_ChatBlockDialog> {
  String? _scope;
  bool _busy = false;
  String? _failure;

  Future<void> _confirm() async {
    final scope = _scope;
    if (scope == null || _busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final error = await widget.onConfirm(scope);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, scope);
      return;
    }
    setState(() {
      _busy = false;
      _failure = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name;
    final options = [
      (
        'chat',
        Icons.speaker_notes_off_outlined,
        'Block messages only',
        "$name can't send you messages and you can't message them. You can still see each other's profiles.",
      ),
      (
        'all',
        Icons.block,
        'Block on LUVZY',
        "$name can't see your profile, stories or activity, and can't message, call or find you on LUVZY. You won't see theirs either.",
      ),
    ];
    return AlertDialog(
      backgroundColor: AppTokens.surface2,
      title: Text('Block $name'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ScopeChoices(
            children: [
              for (final option in options)
                RadioListTile<String>(
                  value: option.$1,
                  groupValue: _scope,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _scope = value),
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppTokens.violet,
                  secondary: Icon(option.$2, color: AppTokens.danger),
                  title: Text(
                    option.$3,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    option.$4,
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          if (_failure != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _failure!,
                  style: const TextStyle(color: AppTokens.danger, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppTokens.danger),
          onPressed: _scope == null || _busy ? null : _confirm,
          child: Text(
            _busy
                ? 'Blocking…'
                : switch (_scope) {
                    'chat' => 'Block messages',
                    'all' => 'Block on LUVZY',
                    _ => 'Block',
                  },
          ),
        ),
      ],
    );
  }
}

/// Groups the scope choices for screen readers.
class _ScopeChoices extends StatelessWidget {
  const _ScopeChoices({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'How far to block',
    explicitChildNodes: true,
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  );
}
