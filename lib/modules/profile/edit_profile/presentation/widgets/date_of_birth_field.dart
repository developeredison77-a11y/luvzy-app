import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/validation/validators.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';

/// Read-only field that opens the date picker. Only adults can be selected.
class DateOfBirthField extends StatelessWidget {
  const DateOfBirthField({
    required this.value,
    required this.onChanged,
    this.errorText,
    this.enabled = true,
    super.key,
  });

  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String? errorText;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final latest = DateTime(now.year - AccountAge.minimum, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      // An empty field opens on 1 January, 25 years ago. Calendar only: the
      // date cannot be typed.
      initialDate: value ?? DateTime(now.year - 25, 1, 1),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      firstDate: DateTime(now.year - AccountAge.maximum),
      lastDate: latest,
      helpText: appText.profileDobLabel,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final date = value;
    return Semantics(
      button: true,
      label: l10n.profileDobLabelRequired,
      excludeSemantics: true,
      value: date == null
          ? null
          : DateFormat.yMMMd(l10n.localeName).format(date),
      child: InkWell(
        onTap: enabled ? () => _pick(context) : null,
        borderRadius: BorderRadius.circular(15),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: l10n.profileDobLabelRequired,
            errorText: errorText,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          ),
          child: Text(
            date == null
                ? l10n.authSetupDobChoose
                : DateFormat.yMMMd(l10n.localeName).format(date),
            style: Styles.quicksand15.copyWith(
              color: date == null ? colors.textDim : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
