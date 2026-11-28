import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/safety_models.dart';
import '../../data/safety_repository.dart';
import '../state/safety_providers.dart';

class _ReportDraft {
  const _ReportDraft({
    required this.category,
    required this.details,
    required this.block,
  });
  final String category;
  final String details;
  final bool block;
}

/// Asks which problem to report for [name], sends `POST /safety/reports` and
/// tells the member what happened. Returns null when the member cancelled or
/// the request failed (an error message was shown), otherwise whether the
/// member is now blocked.
Future<bool?> reportMember(
  BuildContext context,
  WidgetRef ref, {
  required int userId,
  required String name,
}) async {
  final l10n = EnglishText.instance;
  final draft = await showModalBottomSheet<_ReportDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    builder: (context) => _ReportSheet(name: name),
  );
  if (draft == null || !context.mounted) return null;
  try {
    final result = await ref
        .read(safetyRepositoryProvider)
        .report(
          userId: userId,
          category: draft.category,
          details: draft.details,
          block: draft.block,
        );
    if (context.mounted) {
      final key = switch ((result.duplicate, result.blocked)) {
        (true, true) => 'safety.report.duplicate_blocked',
        (true, false) => 'safety.report.duplicate',
        (false, true) => 'safety.report.sent_blocked',
        (false, false) => 'safety.report.sent',
      };
      showLocalMessage(context, l10n.t(key, {'name': name}));
    }
    return result.blocked;
  } catch (error) {
    if (context.mounted) showLocalMessage(context, safetyErrorMessage(error));
    return null;
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.name});
  final String name;
  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _details = TextEditingController();
  String? _category;
  bool _block = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final category = _category;
    final l10n = EnglishText.instance;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Report this profile',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
            ),
            for (final option in memberReportCategories)
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: AppTokens.gold),
                title: Text(l10n.t(option.$2)),
                trailing: _category == option.$1
                    ? const Icon(Icons.check, color: AppTokens.violet)
                    : null,
                selected: _category == option.$1,
                selectedColor: AppTokens.text,
                onTap: () => setState(() => _category = option.$1),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: TextField(
                controller: _details,
                maxLength: memberReportDetailsLimit,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Details (optional)',
                  hintText: 'Tell us what happened',
                ),
              ),
            ),
            CheckboxListTile(
              value: _block,
              onChanged: (value) => setState(() => _block = value ?? false),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                l10n.t('safety.report.also_block', {'name': widget.name}),
                style: const TextStyle(fontSize: 13),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: GradientButton(
                label: 'Send report',
                icon: Icons.flag_outlined,
                onPressed: category == null
                    ? null
                    : () => Navigator.pop(
                        context,
                        _ReportDraft(
                          category: category,
                          details: _details.text,
                          block: _block,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
